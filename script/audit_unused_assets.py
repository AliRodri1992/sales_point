#!/usr/bin/env python3
"""Advisory inventory, never a deletion tool. Run from the repository root."""
from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import subprocess
from collections import defaultdict

import yaml

from script.audit_i18n import leaf_map, load_locale

SOURCE_SUFFIXES = {'.rb', '.erb', '.rake', '.js', '.cjs', '.mjs', '.ts', '.tsx', '.jsx',
                   '.html', '.haml', '.slim', '.json', '.yaml', '.yml', '.py', '.sh'}
TOKEN = re.compile(r'[\w-]+')
DOTTED = re.compile(r'[\w-]+(?:\.[\w-]+)+')
EXAMPLE = re.compile(r'\b(?:it|specify|scenario|example|its|include_examples|it_behaves_like|'
                     r'include_context|shared_examples)\s*(?:\(|[\'"{:]|do\b)')


def tracked_paths(root):
    output = subprocess.check_output(['git', 'ls-files', '-z'], cwd=root)
    return sorted(pathlib.Path(name) for name in output.decode('utf-8').split('\0') if name)


def is_locale(path):
    return path.parts[:2] == ('config', 'locales') and path.suffix in {'.yml', '.yaml'}


def is_spec(path):
    return path.parts[:1] == ('spec',) and path.name.endswith('_spec.rb')


def possible_reference(key, tokens, dotted):
    parts = key.split('.')
    return parts[-1] in tokens or any('.'.join(parts[:i]) in dotted for i in range(2, len(parts) + 1))


def inventory(root, paths):
    paths = sorted(set(paths))
    definitions = defaultdict(list)
    spec_hashes = defaultdict(list)
    no_examples, errors = [], []
    tokens, dotted = set(), set()
    spec_count = locale_count = source_count = 0
    for path in paths:
        try:
            if is_locale(path):
                locale_count += 1
                locale, payload = load_locale(root / path)
                for key, value in leaf_map(payload[locale]).items():
                    definitions[(locale, key)].append((path.as_posix(), value))
                continue
            if path.suffix not in SOURCE_SUFFIXES:
                continue
            if (root / path).is_symlink():
                continue
            raw = (root / path).read_bytes()
            source = raw.decode('utf-8')
            source_count += 1
            tokens.update(TOKEN.findall(source))
            dotted.update(DOTTED.findall(source))
            if is_spec(path):
                spec_count += 1
                spec_hashes[hashlib.sha256(raw).hexdigest()].append(path.as_posix())
                if not EXAMPLE.search(source):
                    no_examples.append(path.as_posix())
        except (OSError, UnicodeError, ValueError, yaml.YAMLError, SystemExit) as error:
            errors.append({'file': path.as_posix(), 'error': str(error)})

    duplicates, conflicts, candidates = [], [], []
    for (locale, key), copies in sorted(definitions.items()):
        first = copies[0][1]
        entry = {'locale': locale, 'key': key, 'files': [path for path, _ in copies]}
        if len(copies) > 1:
            same = all(type(value) is type(first) and value == first for _, value in copies)
            (duplicates if same else conflicts).append(entry)
        # Only application-owned admin strings; indirect and database consumers can still exist.
        if locale == 'es' and key.startswith('admin.') and isinstance(first, str):
            if not possible_reference(key, tokens, dotted):
                candidates.append(entry)
    return {
        'scope': {'tracked_files': len(paths), 'source_files_read': source_count,
                  'spec_files_read': spec_count, 'locale_files_seen': locale_count,
                  'translation_paths': len(definitions)},
        'identical_spec_groups': [group for group in spec_hashes.values() if len(group) > 1],
        'specs_without_recognized_examples': no_examples,
        'identical_translation_definitions': duplicates,
        'conflicting_translation_definitions': conflicts,
        'translation_candidates_without_textual_evidence': candidates,
        'read_errors': errors,
        'warning': 'Candidates are not proof of non-use. Dynamic lookups, Rails conventions, '
                   'database values, shared examples and runtime behavior need manual review.'
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=pathlib.Path, default=pathlib.Path('tmp/unused-assets-audit.json'))
    args = parser.parse_args()
    root = pathlib.Path.cwd()
    report = inventory(root, tracked_paths(root))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report['scope'], ensure_ascii=False))
    for key, value in report.items():
        if isinstance(value, list):
            print(f'{key}: {len(value)}')
    print(report['warning'])
    print(f'Full advisory inventory: {args.output}')


if __name__ == '__main__':
    main()
