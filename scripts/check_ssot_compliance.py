"""Pin SSOT sources, generate the app's content/provenance register, and gate releases.

--write regenerates derived artifacts, never scientific source pins or approvals.
--release additionally requires human decisions bound to this exact source tree.
Passing the ordinary development check is not a scientific release certificate.
"""
import argparse
import hashlib
import json
import re
import subprocess
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONTRACT = Path('contracts/ssot-compliance.json')
GENERATED_SWIFT = Path('APGI-Explorer/Core/ScientificSourcePins+Generated.swift')
GENERATED_CLAIMS = Path('contracts/illustration-register.json')
GENERATED_MANIFEST = Path('contracts/source-build-manifest.json')
APPROVALS = Path('contracts/ssot-approvals.json')
DERIVED = {GENERATED_SWIFT, GENERATED_CLAIMS, GENERATED_MANIFEST, APPROVALS}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def json_text(value):
    return json.dumps(value, indent=2, ensure_ascii=False) + '\n'


def source_files(root):
    """Exact source inventory; generated output and approvals cannot hash themselves."""
    paths = []
    suffixes = {'.swift', '.json', '.py', '.md', '.yml', '.yaml', '.plist', '.xcprivacy',
                '.entitlements', '.pbxproj', '.xcscheme', '.toml', '.sh', '.xcconfig',
                '.png', '.jpg', '.jpeg', '.svg', '.xcworkspacedata'}
    for directory in ['APGI-Explorer', 'APGI-Explorer-iOS', 'APGI-ExplorerTests',
                      'APGI-ExplorerUITests', 'Tests', 'scripts', 'contracts', 'docs',
                      '.github', 'APGI-Explorer.xcodeproj']:
        for path in (root / directory).rglob('*'):
            rel = path.relative_to(root)
            if 'xcuserdata' in rel.parts:
                continue
            core_data = path.name == '.xccurrentversion' or (
                path.name == 'contents' and path.parent.suffix == '.xcdatamodel')
            if path.is_file() and (path.suffix in suffixes or core_data) and rel not in DERIVED:
                paths.append(rel)
    for name in ['Package.swift', 'README.md', 'LICENSE', 'NOTICE.md', '.swift-version',
                 '.gitignore', '.gitleaks.toml', '.swiftlint.yml', '.swiftformat',
                 '.gitattributes', 'exportOptions.plist', 'build_and_notarize.sh',
                 'fastlane/Fastfile', 'APGI-Explorer/.swiftformat']:
        if (root / name).exists():
            paths.append(Path(name))
    return sorted(set(paths))


def outputs(root=ROOT):
    contract = json.loads((root / CONTRACT).read_text())
    files = {str(p): sha((root / p).read_bytes()) for p in source_files(root)}
    tree = sha(json.dumps(files, sort_keys=True, separators=(',', ':')).encode())
    source = root / 'APGI-Explorer/PsychologicalStateExamples.swift'
    text = source.read_text()
    # Each state constructor is captured in full, including numeric coordinates and metadata.
    states = re.findall(r'    PsychologicalState\(\s*id: (\d+),\s*name: "([^"]+)",(.*?)(?=\n    PsychologicalState\(|\n  \]\n)', text, re.S)
    claims = []
    for identifier, name, body in states:
        claims.append({
            'id': f'ILLUSTRATION-{identifier}', 'revision': 1, 'name': name,
            'definition': re.search(r'description: "([^"]+)"', body).group(1),
            'definition_sha256': sha(body.encode()), 'status': 'Proposed',
            'scope': 'Unreviewed educational illustration; no measurement or empirical inference',
            'units': 'Original per-field editorial coordinates; no canonical-parameter mapping',
            'epistemic_tier': 'Tier 3', 'temporal_stratum': None,
            'falsification_severity': None, 'unresolved_reason': 'Not a registered APGI prediction or measurement; no scientific reviewer sign-off',
            'evidence_grade': 'E0', 'evidence_status': 'unresolved',
            'source_id': 'APP-ILLUSTRATIONS', 'locator': f'PsychologicalState id {identifier}',
            'source_sha256': files[str(source.relative_to(root))], 'dependencies': [],
            'validation_ids': ['SSOT-ILLUSTRATIONS', 'StateParameterSummaryTests'],
            'owner': 'APGI Explorer maintainers', 'approval_date': None,
            'supersedes': None, 'change_reason': 'Classify legacy illustration content without upgrading its evidence'
        })
    register = {'schema': 'explorer-illustrations/1', 'claims': claims,
                'transition_status': {'status': 'Proposed', 'evidence_grade': 'E0',
                                     'evidence_status': 'unresolved',
                                     'source': 'APGI-Explorer/StateTransitionModel.swift',
                                     'source_sha256': files['APGI-Explorer/StateTransitionModel.swift'],
                                     'scope': 'Illustrative scenarios; numerical probabilities are not displayed or interpreted as rates'}}
    ssot_hash = contract['sources']['SRC-SSOT-V12D']['sha256']
    swift = f'''// Generated by scripts/check_ssot_compliance.py --write. Do not edit.
import Foundation

nonisolated enum ScientificSourcePins {{
  static let ssotSHA256 = "{ssot_hash}"
  static let questionnaireSHA256 = "{files['APGI-Explorer/QuizModel+Questions.swift']}"
  static let scoringSHA256 = "{files['APGI-Explorer/Core/APGIScorer.swift']}"
  static let sourceTreeSHA256 = "{tree}"
}}
'''
    manifest = {'schema': 'explorer-source-build/1', 'source_tree_sha256': tree,
                'files': [{'path': path, 'sha256': digest} for path, digest in files.items()],
                'software_license': 'MIT', 'scientific_records_license': 'CC-BY-4.0',
                'personal_data_license': 'Private; no public grant',
                'scope': 'Source candidate only; binary hashes, tag, archive DOI and human decisions required for release',
                'ssot_version': '1.2', 'ssot_sha256': ssot_hash}
    return {GENERATED_SWIFT: swift, GENERATED_CLAIMS: json_text(register),
            GENERATED_MANIFEST: json_text(manifest)}


def problems(root=ROOT):
    contract = json.loads((root / CONTRACT).read_text())
    errors = []
    for identifier, record in contract['sources'].items():
        path = root / record['path']
        if not path.exists() or sha(path.read_bytes()) != record['sha256']:
            errors.append(f'{identifier}: source pin mismatch')
    if {r['section'] for r in contract['applicability']} != set(range(1, 33)):
        errors.append('Every SSOT section 1–32 needs exactly one applicability decision')
    if len(contract['applicability']) != 32:
        errors.append('Duplicate applicability decisions')
    for record in contract['applicability']:
        if not record['reason'] or not record['evidence']:
            errors.append(f"Section {record['section']}: missing reason or evidence")
        for path in record['evidence']:
            if not (root / path).is_file():
                errors.append(f'Missing applicability evidence: {path}')
    for path, expected in outputs(root).items():
        if not (root / path).exists() or (root / path).read_text() != expected:
            errors.append(f'{path}: stale generated artifact (run --write)')
    text = (root / 'APGI-Explorer/PsychologicalStateExamples.swift').read_text()
    records = json.loads(outputs(root)[GENERATED_CLAIMS])['claims']
    if not records or len(records) != text.count('    PsychologicalState('):
        errors.append('Illustration register does not cover every state constructor')
    if len({r['id'] for r in records}) != len(records):
        errors.append('Duplicate illustration IDs')
    app = root / 'APGI-Explorer'
    for name in ['ResultsView.swift', 'QuizView.swift', 'ExportView.swift']:
        code = (app / name).read_text()
        for label in ['Temporal Stability', 'Environmental Fit', '"Derived Metrics"']:
            if label in code:
                errors.append(f'{name}: unsupported score label {label}')
    for name in ['StateDetailView.swift', 'ParameterModels.swift']:
        code = (app / name).read_text()
        if ')σ)' in code or '))σ)' in code or 'Text("APGI Parameters")' in code:
            errors.append(f'{name}: illustration presented as a canonical parameter')
    for path in app.rglob('*.swift'):
        code = path.read_text()
        if re.search(r'Text\((?:self\.)?(?:state|nearbyState)\.description\)', code):
            errors.append(f'{path.name}: unqualified scientific illustration description')
    if 'LineMark(' in (app / 'StateComparisonRadar.swift').read_text():
        errors.append('State comparison must not join unlike units on a synthetic axis')
    if 'extractErrorMagnitude' in (app / 'PsychologicalStatesVisualizationView.swift').read_text():
        errors.append('Uncalibrated error conversion returned to state visualization')
    if 'createPsychologicalState(from profile:' in (app / 'EnhancedProfileChart.swift').read_text():
        errors.append('Self-report scores must not be converted into model/state coordinates')
    flags = (app / 'Core/ScoreLabels.swift').read_text()
    if 'static let researchApproved = false' not in flags or 'static let paidProductsApproved = false' not in flags:
        errors.append('Scientific/consent approvals do not authorize research or paid products in this candidate')
    return errors


def valid_date(value):
    if not isinstance(value, str) or not re.fullmatch(r'\d{4}-\d{2}-\d{2}', value):
        return False
    try:
        return date.fromisoformat(value) <= date.today()
    except ValueError:
        return False


def matches_evidence(root, evidence):
    name = evidence.get('path')
    if not isinstance(name, str) or Path(name).is_absolute():
        return False
    try:
        path = (root / name).resolve()
        return (path.is_relative_to(root.resolve()) and path.is_file() and path.stat().st_size > 0
                and sha(path.read_bytes()) == evidence.get('sha256'))
    except (OSError, RuntimeError, ValueError):
        return False


def release_problems(root=ROOT):
    decisions = json.loads((root / APPROVALS).read_text())
    manifest = json.loads(outputs(root)[GENERATED_MANIFEST])
    errors = []
    required = {'scientific_scope', 'independent_scientific_review', 'privacy_retention', 'release_owner'}
    if set(decisions['decisions']) != required:
        errors.append('Release decisions must cover all required roles')
    for role in sorted(required):
        record = decisions['decisions'].get(role, {})
        if (record.get('decision') != 'approved' or not isinstance(record.get('reviewer'), str)
                or not record['reviewer'].strip()
                or not valid_date(record.get('date'))
                or record.get('source_tree_sha256') != manifest['source_tree_sha256']):
            errors.append(f'{role}: human approval for this exact source tree is pending')
        evidence = record.get('evidence')
        if not isinstance(evidence, dict) or not evidence.get('path') or not evidence.get('sha256'):
            errors.append(f'{role}: retained review evidence is pending')
        elif not matches_evidence(root, evidence):
            errors.append(f'{role}: review evidence checksum mismatch')
    independent = decisions['decisions'].get('independent_scientific_review', {})
    author = decisions['decisions'].get('scientific_scope', {})
    if (independent.get('reviewer') and str(independent['reviewer']).strip().casefold()
            == str(author.get('reviewer')).strip().casefold()):
        errors.append('Scientific reviewer must be independent of the scope author')
    release = decisions.get('release', {})
    for field in ['immutable_tag', 'archive_doi', 'binary_path', 'binary_sha256', 'verification_artifact']:
        if not release.get(field):
            errors.append(f'Release {field}: pending')
    if release.get('binary_sha256') and not re.fullmatch(r'[a-f0-9]{64}', release['binary_sha256']):
        errors.append('Release binary_sha256 is not a SHA-256 digest')
    if release.get('binary_path'):
        binary = (root / release['binary_path']).resolve()
        if not binary.is_relative_to(root.resolve()) or not binary.is_file():
            errors.append('Release binary artifact is absent from the candidate workspace')
        elif sha(binary.read_bytes()) != release.get('binary_sha256'):
            errors.append('Release binary artifact checksum mismatch')
    verification = release.get('verification_artifact')
    if verification:
        if not isinstance(verification, dict) or not verification.get('path') or not verification.get('sha256'):
            errors.append('Release verification artifact needs a retained path and checksum')
        elif not matches_evidence(root, verification):
            errors.append('Release verification evidence checksum mismatch')
    if release.get('archive_doi') and not re.fullmatch(r'10\.\d{4,9}/\S+', release['archive_doi']):
        errors.append('Release archive DOI is malformed; owner must verify its resolution')
    if release.get('immutable_tag'):
        try:
            tag = subprocess.check_output(['git', 'rev-parse', '--verify',
                        'refs/tags/' + release['immutable_tag'] + '^{commit}'], cwd=root,
                        text=True, stderr=subprocess.DEVNULL).strip()
            head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip()
            if tag != head:
                errors.append('Release tag does not identify the checked-out candidate')
        except subprocess.CalledProcessError:
            errors.append('Release tag is not present in the candidate repository')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--write', action='store_true')
    parser.add_argument('--release', action='store_true')
    args = parser.parse_args()
    if args.write:
        for path, content in outputs().items():
            (ROOT / path).write_text(content)
    errors = problems()
    if args.release:
        errors += release_problems()
    if errors:
        raise SystemExit('\n'.join(errors))
    print('SSOT development controls passed: pinned sources, 32-section applicability, illustration records and provenance. Human release approval is a separate gate.')


if __name__ == '__main__':
    main()
