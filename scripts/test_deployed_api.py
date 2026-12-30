import copy
import json
import unittest

import check_deployed_api as c


class DeployedAPITests(unittest.TestCase):
    def setUp(self):
        self.sealed = json.loads((c.ROOT / 'contracts/explorer-research-v1.json').read_text())
        self.pin = json.loads((c.ROOT / 'contracts/explorer-instrument-pin.json').read_text())
        self.live = copy.deepcopy(self.sealed)

    def compare(self, instrument=None):
        return c.compare(self.sealed, self.pin, self.live, {'instrument': instrument or self.pin})

    def test_matching_deployment_passes(self):
        self.assertEqual(self.compare(), ([], []))

    def test_missing_operation_fails(self):
        del self.live['paths']['/v1/explorer/config']
        self.assertEqual(self.compare()[0], ['not deployed: GET /v1/explorer/config'])

    def test_changed_instrument_fails(self):
        self.assertEqual(len(self.compare(dict(self.pin, sha256='0' * 64))[0]), 1)

    def test_changed_schema_warns(self):
        self.live['components']['schemas']['ConsentGrantRequest']['properties'].pop('consent_text')
        errors, warnings = self.compare()
        self.assertEqual(errors, [])
        self.assertEqual(warnings, ['schema differs from the sealed contract: ConsentGrantRequest'])


if __name__ == '__main__':
    unittest.main()
