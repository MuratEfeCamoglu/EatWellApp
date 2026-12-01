"""Create isolated before/after UI capture projects without editing app sources."""
from pathlib import Path
import json
import shutil
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
STAGING = ROOT.parent / '.denge-design-comparison'
OUTPUT = ROOT / 'output' / 'design-comparison'

def main():
    STAGING.mkdir(exist_ok=True)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    manifest_path = OUTPUT / 'capture_manifest.json'
    baseline = (json.loads(manifest_path.read_text(encoding='utf-8'))['before_commit']
                if manifest_path.exists() else
                subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip())
    archive = STAGING / 'baseline.zip'
    subprocess.run(['git', 'archive', '--format=zip', f'--output={archive}', baseline,
                    'lib', 'assets', 'pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml'],
                   cwd=ROOT, check=True)
    before = STAGING / 'before'
    before.mkdir(exist_ok=True)
    with zipfile.ZipFile(archive) as source:
        source.extractall(before)
    after = STAGING / 'after'
    after.mkdir(exist_ok=True)
    for name in ['lib', 'assets', 'shaders']:
        shutil.copytree(ROOT / name, after / name, dirs_exist_ok=True)
    for name in ['pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml']:
        shutil.copy2(ROOT / name, after / name)
    capture = (ROOT / 'tool/visual_comparison_capture.dart.txt').read_text(encoding='utf-8')
    for name, project in [('before', before), ('after', after)]:
        (project / 'test').mkdir(exist_ok=True)
        (project / 'test/capture_designs_test.dart').write_text(capture, encoding='utf-8')
        search = project / 'lib/screens/search/search_screen.dart'
        text = search.read_text(encoding='utf-8')
        sheet = 'showLiquidGlassBottomSheet' if name == 'after' else 'showModalBottomSheet'
        # Expose the existing private widget only in the disposable capture copy.
        # Its implementation is not recreated or restyled by the capture harness.
        text += f'''
Future<void> showPhotoMatchesForComparison(BuildContext context) => {sheet}<void>(
  context: context,
  builder: (context) => _PhotoMatchSheet(
    candidates: MockData.searchResults.take(3).toList(),
    onPick: (_) {{}},
  ),
);
'''
        search.write_text(text, encoding='utf-8')
        (OUTPUT / name).mkdir(exist_ok=True)
    (OUTPUT / 'capture_manifest.json').write_text(json.dumps({
        'before_commit': baseline,
        'after_source': 'Current working tree at capture time',
        'method': 'Actual Flutter widgets rendered in isolated flutter_test projects',
        'logical_viewport': [390, 844], 'pixel_ratio': 2,
        'fixture': {'name': 'Elif Yılmaz', 'date': '2026-12-01',
                    'weight_kg': 70, 'goal_weight_kg': 65, 'calorie_goal': 1850,
                    'water_glasses': 2, 'meal': 'One serving of Menemen'},
        'notes': 'Private photo sheet is exposed by a wrapper only in capture copies. '
                 'Original application and emulator user data are not modified by these captures.'
    }, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps({'before': str(before), 'after': str(after), 'output': str(OUTPUT)}))

if __name__ == '__main__':
    main()
