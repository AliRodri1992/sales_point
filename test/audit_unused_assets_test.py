import pathlib
import tempfile
import unittest

from script.audit_unused_assets import inventory


class UnusedAssetsInventoryTest(unittest.TestCase):
    def test_reports_duplicates_and_candidates_without_deleting_sources(self):
        files = {
            'config/locales/es.yml': 'es: {admin: {demo: {used: Hola, ghost_text: Adios, copied: Igual}}}',
            'config/locales/demo.es.yml': 'es: {admin: {demo: {copied: Igual}}}',
            'config/locales/extra.es.yml': 'es: {admin: {other: {dynamic: Valor}}}',
            'app/views/demo.html.erb': "<%= t('admin.demo.used') %>",
            'app/helpers/demo_helper.rb': 'def label(key); t("admin.other.#{key}"); end',
            'spec/models/a_spec.rb': 'RSpec.describe A do\n  it("works") { expect(true).to be true }\nend',
            'spec/models/b_spec.rb': 'RSpec.describe A do\n  it("works") { expect(true).to be true }\nend',
            'spec/models/c_spec.rb': 'RSpec.describe C do\nend',
        }
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            for name, content in files.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content, encoding='utf-8')
            report = inventory(root, [pathlib.Path(name) for name in files])
            self.assertEqual(report['scope']['spec_files_read'], 3)
            self.assertEqual(len(report['identical_spec_groups']), 1)
            self.assertEqual(report['specs_without_recognized_examples'], ['spec/models/c_spec.rb'])
            self.assertEqual([row['key'] for row in report['identical_translation_definitions']],
                             ['admin.demo.copied'])
            candidates = {row['key'] for row in report['translation_candidates_without_textual_evidence']}
            self.assertIn('admin.demo.ghost_text', candidates)
            self.assertNotIn('admin.demo.used', candidates)
            self.assertNotIn('admin.other.dynamic', candidates)
            self.assertFalse(report['read_errors'])
            for name, content in files.items():
                self.assertEqual((root / name).read_text(encoding='utf-8'), content)

    def test_conflicting_definitions_are_not_identical(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            locales = root / 'config/locales'
            locales.mkdir(parents=True)
            (locales / 'a.es.yml').write_text('es: {admin: {key: Uno}}', encoding='utf-8')
            (locales / 'b.es.yml').write_text('es: {admin: {key: Dos}}', encoding='utf-8')
            report = inventory(root, [path.relative_to(root) for path in locales.iterdir()])
            self.assertFalse(report['identical_translation_definitions'])
            self.assertEqual(report['conflicting_translation_definitions'][0]['key'], 'admin.key')


if __name__ == '__main__':
    unittest.main()
