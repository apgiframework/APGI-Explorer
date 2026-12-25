import json
import shutil
import tempfile
import unittest
from pathlib import Path

import check_ssot_compliance as gate


class SSOTComplianceTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        paths = set(gate.source_files(gate.ROOT)) | gate.DERIVED
        for rel in paths:
            source = gate.ROOT / rel
            if source.is_file():
                (self.root / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, self.root / rel)

    def test_current_tree_and_every_illustration_are_checked(self):
        self.assertEqual(gate.problems(self.root), [])
        register = json.loads(gate.outputs(self.root)[gate.GENERATED_CLAIMS])
        self.assertGreater(len(register['claims']), 0)
        self.assertTrue(all(r['evidence_grade'] == 'E0' and r['approval_date'] is None for r in register['claims']))

    def test_source_drift_fails_even_if_outputs_are_regenerated(self):
        source = self.root / 'contracts/ssot-v1.2/symbols.json'
        source.write_text(source.read_text() + '\n')
        for path, text in gate.outputs(self.root).items():
            (self.root / path).write_text(text)
        self.assertTrue(any('source pin mismatch' in p for p in gate.problems(self.root)))

    def test_inventory_covers_storage_schema_and_ignores_personal_xcode_settings(self):
        personal = self.root / 'APGI-Explorer.xcodeproj/xcuserdata/local.xcuserdatad/settings.plist'
        personal.parent.mkdir(parents=True, exist_ok=True)
        personal.write_text('local preferences')
        inventory = set(gate.source_files(self.root))
        self.assertNotIn(personal.relative_to(self.root), inventory)
        model = Path('APGI-Explorer/APGIExplorer.xcdatamodeld')
        self.assertIn(model / '.xccurrentversion', inventory)
        for version in ('APGISignature', 'APGISignature 2'):
            self.assertIn(model / f'{version}.xcdatamodel/contents', inventory)
        self.assertEqual(gate.problems(self.root), [])
        (self.root / model / '.xccurrentversion').write_text('changed')
        self.assertTrue(any(str(gate.GENERATED_MANIFEST) in p for p in gate.problems(self.root)))

    def test_hand_edited_generated_claims_fail(self):
        path = self.root / gate.GENERATED_CLAIMS
        record = json.loads(path.read_text())
        record['claims'][0]['evidence_grade'] = 'E5'
        path.write_text(json.dumps(record))
        self.assertTrue(any('stale generated artifact' in p for p in gate.problems(self.root)))

    def test_changed_scoring_invalidates_writer_and_manifest(self):
        source = self.root / 'APGI-Explorer/Core/APGIScorer.swift'
        source.write_text(source.read_text().replace('* 25', '* 26'))
        failures = gate.problems(self.root)
        self.assertTrue(any(str(gate.GENERATED_SWIFT) in p for p in failures))
        self.assertTrue(any(str(gate.GENERATED_MANIFEST) in p for p in failures))

    def test_evidence_must_belong_to_the_candidate(self):
        evidence = {'path': 'README.md', 'sha256': gate.sha((self.root / 'README.md').read_bytes())}
        self.assertTrue(gate.matches_evidence(self.root, evidence))
        nested = self.root / 'subfolder'
        nested.mkdir()
        (nested / 'pointer').symlink_to(self.root / 'README.md')
        for name in ['../README.md', str(self.root / 'README.md'), 'pointer']:
            self.assertFalse(gate.matches_evidence(nested, dict(evidence, path=name)))

    def test_review_dates_must_be_real_and_not_in_the_future(self):
        self.assertTrue(gate.valid_date('2024-02-29'))
        for value in [None, 1, '2025-02-29', '2025-13-01', '9999-12-31']:
            self.assertFalse(gate.valid_date(value))

    def test_missing_human_decisions_block_release(self):
        failures = gate.release_problems(self.root)
        self.assertTrue(any('scientific_scope' in p for p in failures))
        self.assertTrue(any('independent_scientific_review' in p for p in failures))
        self.assertTrue(any('binary_sha256' in p for p in failures))

    def test_injected_score_interpretation_is_rejected(self):
        path = self.root / 'APGI-Explorer/ResultsView.swift'
        path.write_text(path.read_text() + '\nlet invalidLabel = "Temporal Stability"\n')
        self.assertTrue(any('unsupported score label' in p for p in gate.problems(self.root)))


if __name__ == '__main__':
    unittest.main()
