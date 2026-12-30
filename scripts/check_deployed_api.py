"""Read-only check that the deployed API serves the sealed Explorer research contract.

Fails when a sealed operation is not deployed or the deployed instrument differs from
contracts/explorer-instrument-pin.json. Prints a warning when a sealed operation or schema has
changed; review it and re-pin with check_api_contract_pin.py --update.

It sends unauthenticated GET requests only. It does not test sign-in, enrolment or uploads, and a
pass is not approval to enable research.
"""
import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def fetch(url):
    request = urllib.request.Request(url, headers={'Accept': 'application/json', 'User-Agent': 'contract-check'})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def compare(sealed, pin, openapi, config):
    """Return (errors, warnings) for a deployed OpenAPI document and Explorer config."""
    errors, warnings = [], []
    for path, methods in sealed['paths'].items():
        for method, operation in methods.items():
            deployed = openapi.get('paths', {}).get(path, {}).get(method)
            if deployed is None:
                errors.append(f'not deployed: {method.upper()} {path}')
            elif deployed != operation:
                warnings.append(f'operation differs from the sealed contract: {method.upper()} {path}')
    schemas = openapi.get('components', {}).get('schemas', {})
    for name, schema in sealed['components']['schemas'].items():
        if schemas.get(name) != schema:
            warnings.append(f'schema differs from the sealed contract: {name}')
    if config.get('instrument') != pin:
        errors.append('deployed instrument differs from contracts/explorer-instrument-pin.json')
    return errors, warnings


def main():
    base = json.loads((ROOT / 'contracts/identifiers.json').read_text())['api']
    sealed = json.loads((ROOT / 'contracts/explorer-research-v1.json').read_text())
    pin = json.loads((ROOT / 'contracts/explorer-instrument-pin.json').read_text())
    try:
        openapi, config = fetch(base + '/openapi.json'), fetch(base + '/v1/explorer/config')
    except (OSError, ValueError) as error:
        print(f'ERROR: deployed API could not be read: {error}')
        return 1
    errors, warnings = compare(sealed, pin, openapi, config)
    for message in warnings:
        print('WARNING:', message)
    for message in errors:
        print('ERROR:', message)
    if errors:
        return 1
    count = sum(len(methods) for methods in sealed['paths'].values())
    print(f'Deployed API serves all {count} sealed research operations and the pinned instrument. '
          f'Server research_enabled={config.get("research_enabled")}.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
