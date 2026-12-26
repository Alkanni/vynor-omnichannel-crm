#!/usr/bin/env python3
"""Deterministic source inventory and explicit architecture review receipts (stdlib only)."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import quote, unquote

ROOT = Path(__file__).resolve().parents[2]
ATLAS = ROOT / 'docs/architecture'
MANIFEST = ATLAS / 'manifest.json'
GROUP_DOCS = {
    'identity': ['domains.md', 'access.md', 'flows.md'],
    'ai': ['domains.md', 'flows.md', 'code-map.md', 'decisions/README.md'],
    'bookings': ['domains.md', 'flows.md', 'code-map.md'],
    'catalog': ['domains.md', 'flows.md', 'code-map.md'],
    'messaging': ['domains.md', 'flows.md', 'code-map.md', 'access.md'],
    'frontend': ['domains.md', 'access.md', 'runtime.md'],
    'data': ['data.md', 'domains.md', 'code-map.md'],
    'runtime': ['README.md', 'runtime.md', 'maintenance.md'],
}
SOURCE_ROOTS = ('app/', 'lib/', 'config/', 'db/', 'docker/', 'deployment/', 'deploy/', 'enterprise/', 'custom/', '.github/', 'scripts/')
SOURCE_FILES = {'Gemfile', 'Gemfile.lock', 'package.json', 'pnpm-lock.yaml', '.ruby-version', '.node-version', 'Rakefile', 'config.ru', 'tailwind.config.js', '.env.example', '.nvmrc', '.browserslistrc', '.dockerignore', 'Capfile', 'Makefile', 'app.json', 'postcss.config.js', 'workbox-config.js', 'VERSION_CW', 'VERSION_CWCTL'}
LEGACY = {'account_saml_settings', 'agent_capacity_policies', 'applied_slas', 'article_embeddings', 'calls', 'companies', 'conversation_outcomes', 'custom_roles', 'inbox_capacity_limits', 'sla_events', 'sla_policies'}
TABLE_GROUPS = {
    'identity': {'accounts', 'users', 'account_users', 'access_tokens', 'user_sessions', 'teams', 'team_members', 'agent_sessions', 'leaves'},
    'conversations': {'contacts', 'contact_inboxes', 'conversations', 'conversation_participants', 'messages', 'attachments', 'mentions', 'notes'},
    'channels': {'inboxes', 'inbox_members', 'working_hours', 'assignment_policies', 'inbox_assignment_policies'},
    'automation': {'campaigns', 'campaign_recipients', 'automation_rules', 'automation_rule_pending_executions', 'macros', 'agent_bots', 'agent_bot_inboxes', 'canned_responses', 'csat_survey_responses', 'email_templates'},
    'content': {'portals', 'portals_members', 'articles', 'categories', 'related_categories', 'folders'},
    'platform': {'installation_configs', 'platform_apps', 'platform_app_permissibles', 'platform_banners', 'integrations_hooks', 'webhooks', 'dashboard_apps', 'custom_attribute_definitions', 'custom_filters', 'labels', 'tags', 'taggings', 'audits'},
    'reporting': {'reporting_events', 'reporting_events_rollups', 'notifications', 'notification_settings', 'notification_subscriptions'},
}


def git(*args):
    return subprocess.check_output(['git', '-C', str(ROOT), *args], text=True).strip()


def digest(data):
    return hashlib.sha256(data).hexdigest()


def source_group(path):
    if path.startswith('app/javascript/'):
        return 'frontend'
    if path.startswith('db/'):
        return 'data'
    if path.startswith(('config/', 'docker/', 'deployment/', 'deploy/', '.github/', 'scripts/')) or not '/' in path:
        return 'runtime'
    if 'booking' in path:
        return 'bookings'
    if ('ai_agent' in path or 'ai_agents' in path) and any(word in path for word in ('product', 'promotion', 'catalog')):
        return 'catalog'
    if 'ai_agent' in path:
        return 'ai'
    if any(word in path for word in ('/policies/', '/devise', '/account', '/user', '/team', 'auth', '/platform/')):
        return 'identity'
    return 'messaging'


def sources():
    paths = sorted(set(git('ls-files', '--cached', '--others', '--exclude-standard', '-z').split('\0')))
    result = {group: {} for group in GROUP_DOCS}
    for path in paths:
        if not path or not (ROOT / path).is_file():
            continue
        if '/specs/' in path or '.spec.' in path or '.story.' in path:
            continue
        if not (path.startswith(SOURCE_ROOTS) or path in SOURCE_FILES or path.startswith(('Procfile', 'docker-compose', 'vite'))):
            continue
        result[source_group(path)][path] = digest((ROOT / path).read_bytes())
    return result


def fingerprint(files):
    return digest(json.dumps(files, sort_keys=True).encode())


def cell(value):
    return str(value).replace('|', '&#124;').replace('\n', '<br>')


def link(path, line=None):
    return f'[{path}](../../../{quote(path)}' + (f'#L{line}' if line else '') + ')'


def table_group(name):
    if name.startswith(('captain_', 'copilot_')) or name in LEGACY:
        return 'legacy'
    if name.startswith('ai_agent_product') or name.startswith('ai_agent_promotion'):
        return 'catalog'
    if name.startswith('ai_agent'):
        return 'ai'
    if name == 'bookings':
        return 'bookings'
    if name.startswith(('active_storage_', 'action_mailbox_')):
        return 'framework'
    if name.startswith('channel_'):
        return 'channels'
    if name.startswith('data_import'):
        return 'imports'
    for group, names in TABLE_GROUPS.items():
        if name in names:
            return group
    raise ValueError(f'Unclassified table: {name}; review TABLE_GROUPS')


def schema_tables():
    source = (ROOT / 'db/schema.rb').read_text()
    tables = []
    for match in re.finditer(r'^  create_table "([^"]+)"(.*?) do \|t\|\n(.*?)^  end$', source, re.M | re.S):
        name, options, body = match.groups()
        tables.append((name, options, body, source[:match.start()].count('\n') + 1))
    if len(tables) != len(re.findall(r'^  create_table ', source, re.M)):
        raise ValueError('Unsupported create_table syntax; update schema parser')
    return tables, re.findall(r'^  add_foreign_key .+$', source, re.M)


def generated():
    outputs = {}
    groups = sources()
    inventory = ['# Generated inventory coverage', '', 'Mechanical inventory, not a claim that every function was behaviorally verified.', '', '| Review group | Source files | Catalog |', '|---|---:|---|']
    for group, files in groups.items():
        lines = [f'# Source inventory: {group}', '', 'Generated by `scripts/architecture/atlas.py generate`. Paths are relative to the repository.',
                 'Ruby entries are lexical class/module and method declarations (including private methods), not AST ownership or a call graph. Multiline signatures and metaprogrammed methods require source inspection. Frontend entries identify files; behavior is traced in the authored atlas.', '', '| Source | Declarations / navigation |', '|---|---|']
        for path in files:
            declarations = []
            if path.endswith('.rb'):
                for number, line in enumerate((ROOT / path).read_text(errors='replace').splitlines(), 1):
                    if re.match(r'^\s*(class |module |def )', line):
                        declarations.append(f'L{number}: `{cell(line.strip())}`')
            lines.append(f'| {link(path)} | {"<br>".join(declarations) or "File inventory; see source"} |')
        if group == 'frontend':
            header, rows = lines[:7], lines[7:]
            index_lines = ['# Frontend source inventory', '', 'Files are split into bounded pages so GitHub can render the catalog. Paths are sorted; this is mechanical coverage, not an assertion of active feature availability.', '']
            for offset in range(0, len(rows), 400):
                page = f'source-frontend-{offset // 400 + 1:02}.md'
                outputs[f'generated/{page}'] = '\n'.join(header + rows[offset:offset + 400]) + '\n'
                index_lines.append(f'- [Files {offset + 1}–{min(offset + 400, len(rows))}]({page})')
            lines = index_lines
        outputs[f'generated/source-{group}.md'] = '\n'.join(lines) + '\n'
        inventory.append(f'| {group} | {len(files)} | [Source catalog](source-{group}.md) |')
    tables, foreign_keys = schema_tables()
    inventory += ['', f'Schema: **{len(tables)} tables**, **{len(foreign_keys)} explicit foreign-key declarations**.', '', '| Table | Domain | Dictionary |', '|---|---|---|']
    by_domain = {}
    for name, options, body, line in tables:
        group = table_group(name)
        inventory.append(f'| `{name}` | {group} | [{name}](data-{group}.md#{name.replace("_", "-")}) |')
        by_domain.setdefault(group, []).append((name, options, body, line))
    outputs['generated/coverage.md'] = '\n'.join(inventory) + '\n'
    for group, members in by_domain.items():
        lines = [f'# Data dictionary: {group}', '', 'Generated from schema declarations; not a production database inspection.',
                 'No `null: false` means nullable. No explicit default means no default declared here. SQL expressions are preserved, not evaluated.',
                 'The implicit primary key is NOT NULL; its type defaults to Rails bigint unless the table options override it. `id: false` means no implicit key.', '', '| Table | Source | Table options |', '|---|---|---|']
        for name, options, _, line in members:
            lines.append(f'| `{name}` | {link("db/schema.rb", line)} | `{cell(options.lstrip(", "))}` |')
        for name, options, body, _ in members:
            lines += ['', f'## {name}', '', '| Column | Type | Nullable | Options: default, precision, limit, etc. |', '|---|---|---|---|']
            if 'id: false' not in options:
                id_type = re.search(r'id: :(\w+)', options)
                lines.append(f'| `id` | {id_type[1] if id_type else "bigint"} (implicit primary key) | no | generated identity/sequence |')
            indexes = []
            for declaration in body.splitlines():
                declaration = declaration.strip()
                if declaration.startswith('t.index') or declaration.startswith('t.check_constraint'):
                    indexes.append(declaration)
                    continue
                column = re.match(r't\.(\w+) "([^"]+)"(.*)$', declaration)
                if not column:
                    if declaration:
                        raise ValueError(f'Unsupported schema declaration in {name}: {declaration}')
                    continue
                kind, column_name, column_options = column.groups()
                lines.append(f'| `{column_name}` | `{kind}` | {"no" if "null: false" in column_options else "yes"} | `{cell(column_options.lstrip(", "))}` |')
            related = [key for key in foreign_keys if key.startswith(f'  add_foreign_key "{name}"')]
            lines += ['', 'Indexes / check constraints / outgoing physical foreign keys:', '', '```ruby', *indexes, *[key.strip() for key in related], '```']
        outputs[f'generated/data-{group}.md'] = '\n'.join(lines) + '\n'
        # Physical graph: cardinalities use actual nullable columns, never ORM assumptions.
        graph = ['erDiagram', '    direction LR']
        names = {table[0] for table in members}
        for name, options, body, _ in members:
            graph.append(f'    {name} {{')
            if 'id: false' not in options:
                graph.append('        integer id PK')
            columns = re.findall(r't\.(\w+) "([^"]+)"', body)
            selected = [(kind, col) for kind, col in columns if col.endswith(('_id', '_type')) or col in ('name', 'status', 'content', 'email')][:5]
            for kind, col in selected:
                graph.append(f'        {kind} {col}')
            graph.append('    }')
        relationships = {}
        for key in foreign_keys:
            match = re.match(r'  add_foreign_key "([^"]+)", "([^"]+)"(.*)', key)
            child, parent, options = match.groups()
            if child not in names:
                continue
            column = re.search(r'column: "([^"]+)"', options)
            col = column[1] if column else ({'inboxes': 'inbox'}.get(parent, parent.removesuffix('s')) + '_id')
            body = next(table[2] for table in members if table[0] == child)
            column_line = next(line for line in body.splitlines() if f'"{col}"' in line and not line.strip().startswith('t.index'))
            parent_end = '||' if 'null: false' in column_line else '|o'
            relationships.setdefault((child, parent, parent_end), []).append(col)
        for (child, parent, parent_end), columns in relationships.items():
            label = ' / '.join(columns)
            graph.append(f'    {child} }}o--{parent_end} {parent} : "FK {label}"')
        outputs[f'diagrams/erd-physical-{group}.mmd'] = '\n'.join(graph) + '\n'
    lines = ['# Route declarations', '', 'Static Rails route DSL inventory; nesting is preserved. This is not expanded `rails routes` output. Resolve concerns, mounts and constraints in source.', '', '```ruby']
    source = (ROOT / 'config/routes.rb').read_text()
    lines += [f'{number:4}: {line}' for number, line in enumerate(source.splitlines(), 1) if line.strip() and not line.lstrip().startswith('#')]
    outputs['generated/routes.md'] = '\n'.join(lines + ['```', ''])
    # Preserve raw ORM declarations instead of guessing foreign keys, inverse relations, or class names.
    lines = ['# ORM associations', '', 'Lexical declarations from app/models; not physical foreign keys. Multiline options are shown in source. `optional: true`, conditions and scopes can alter cardinality.', '', '| Model source | Association declaration |', '|---|---|']
    for path in sorted((ROOT / 'app/models').rglob('*.rb')):
        for number, line in enumerate(path.read_text().splitlines(), 1):
            if re.match(r'^\s*(belongs_to|has_many|has_one|has_and_belongs_to_many) ', line):
                lines.append(f'| {link(str(path.relative_to(ROOT)), number)} | `{cell(line.strip())}` |')
    outputs['generated/associations.md'] = '\n'.join(lines) + '\n'
    return outputs


def check(strict):
    # Drift and stale inventories wait for the batch review PR; --strict (batch PRs) fails on them.
    errors, pending, drifted = [], [], []
    expected = generated()
    for path, content in expected.items():
        target = ATLAS / path
        if not target.exists() or target.read_text() != content:
            pending.append(f'Generated output stale: {path}; run generate')
    actual_generated = {str(p.relative_to(ATLAS)) for p in (ATLAS / 'generated').glob('*.md')}
    actual_generated |= {str(p.relative_to(ATLAS)) for p in (ATLAS / 'diagrams').glob('erd-physical-*.mmd')}
    for obsolete in actual_generated - set(expected):
        pending.append(f'Obsolete generated output: {obsolete}; run generate')
    manifest = json.loads(MANIFEST.read_text())
    groups = sources()
    if set(manifest['groups']) != set(groups):
        errors.append('Review group set differs')
    for group, files in groups.items():
        receipt = manifest['groups'].get(group, {})
        if receipt.get('source_sha256') != fingerprint(files):
            drifted.append(group)
            pending.append(f'Source drift: {group}; review {", ".join(GROUP_DOCS[group])}, regenerate, then record review')
        if not re.fullmatch(r'[0-9a-f]{40}', receipt.get('reviewed_commit', '')) or not receipt.get('review_note', '').strip():
            errors.append(f'Missing review provenance: {group}')
        for doc in GROUP_DOCS[group]:
            if not (ATLAS / doc).is_file():
                errors.append(f'Missing domain document: {doc}')
    for doc in list(ATLAS.rglob('*.md')) + list((ROOT / '.ai-context').rglob('*.md')):
        content = re.sub(r'^```[^\n]*\n.*?^```[ \t]*$', '', doc.read_text(), flags=re.M | re.S)
        content = re.sub(r'`[^`\n]+`', '', content)
        for dest in re.findall(r'\]\(([^)]+)\)', content):
            if '://' in dest or dest.startswith(('#', 'mailto:')):
                continue
            path = unquote(dest.split('#')[0])
            if path and not (doc.parent / path).exists():
                errors.append(f'Broken local link: {doc.relative_to(ROOT)} -> {dest}')
    diagrams = json.loads((ATLAS / 'diagrams/rendered.json').read_text())
    source_diagrams = {p.name for p in (ATLAS / 'diagrams').glob('*.mmd')}
    if set(diagrams) != source_diagrams:
        errors.append('Rendered diagram inventory differs from source')
    for name in source_diagrams:
        svg = ATLAS / 'diagrams' / name.replace('.mmd', '.svg')
        pair = diagrams.get(name, {})
        if pair.get('config_sha256') != digest((ROOT / 'scripts/architecture/mermaid.json').read_bytes()) or pair.get('source_sha256') != digest((ATLAS / 'diagrams' / name).read_bytes()) or not svg.exists() or pair.get('svg_sha256') != digest(svg.read_bytes()):
            errors.append(f'Stale diagram render: {name}; render and visually inspect')
    # index.yaml is JSON, a YAML 1.2 subset, to keep this check stdlib-only.
    index = json.loads((ROOT / '.ai-context/index.yaml').read_text())
    for entry in index['documents']:
        if not re.fullmatch(r'[0-9a-f]{40}', entry['last_analyzed_commit']):
            errors.append(f'Invalid context baseline: {entry["path"]}')
        if not (ROOT / '.ai-context' / entry['path']).is_file():
            errors.append(f'Missing context document: {entry["path"]}')
    if strict:
        errors = pending + errors
    else:
        for item in pending:
            print(f'::warning::{item}', file=sys.stderr)
    for error in errors:
        print(error, file=sys.stderr)
    if errors:
        return 1
    summary = f'{sum(map(len, groups.values()))} source files, {len(schema_tables()[0])} tables, {len(source_diagrams)} rendered diagrams; links and provenance valid.'
    if pending:
        print(f'Atlas pending batch review (groups: {", ".join(drifted) or "none"}; warnings: {len(pending)}): {summary}')
    else:
        print(f'Atlas current: {summary}')
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    sub.add_parser('generate', help='Regenerate mechanical inventory; does NOT attest narrative accuracy')
    check_parser = sub.add_parser('check', help='Check renders and references; report source drift and stale generated files as warnings')
    check_parser.add_argument('--strict', action='store_true', help='Also fail on source drift and stale generated files (batch review PRs)')
    review = sub.add_parser('review', help='Attest an actual source/narrative review; never run as automatic CI repair')
    review.add_argument('--group', choices=[*GROUP_DOCS, 'all'], required=True)
    review.add_argument('--note', required=True)
    args = parser.parse_args()
    if args.command == 'generate':
        outputs = generated()
        obsolete = list((ATLAS / 'generated').glob('*.md')) + list((ATLAS / 'diagrams').glob('erd-physical-*.mmd'))
        for path in obsolete:
            if str(path.relative_to(ATLAS)) not in outputs:
                path.unlink()
        for path, content in outputs.items():
            (ATLAS / path).parent.mkdir(parents=True, exist_ok=True)
            (ATLAS / path).write_text(content)
        print(f'Generated {len(outputs)} inventories/physical diagrams; review receipts unchanged.')
        return 0
    if args.command == 'review':
        if len(args.note.strip()) < 20:
            parser.error('Review note must explain what was checked (at least 20 characters)')
        manifest = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else {'version': 1, 'groups': {}}
        for group, files in sources().items():
            if args.group in ('all', group):
                manifest['groups'][group] = {'documents': GROUP_DOCS[group], 'source_count': len(files), 'source_sha256': fingerprint(files), 'reviewed_commit': git('rev-parse', 'HEAD'), 'review_note': args.note}
        MANIFEST.write_text(json.dumps(manifest, indent=2, sort_keys=True) + '\n')
        print('Review receipt recorded. Run check --strict; commit generated outputs and receipts together in the batch review PR.')
        return 0
    return check(args.strict)


if __name__ == '__main__':
    sys.exit(main())
