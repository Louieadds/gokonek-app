"""Sends one .aab to Google Play's production track (used by playstore.yml). No secrets here: the token comes from GitHub's short-lived sign-in."""
import json, os, sys, urllib.error, urllib.request

PKG, AAB, CODE, NAME = 'com.gokonek.app', sys.argv[1], sys.argv[2], sys.argv[3]
NOTES = open(os.path.join(os.path.dirname(__file__), 'play_release_notes.txt'), encoding='utf-8').read().strip()[:500]
API = 'https://androidpublisher.googleapis.com'
TOKEN = os.environ['PLAY_TOKEN']


def call(method, path, body=None, ctype='application/json', timeout=120):
    data = body if isinstance(body, bytes) else (json.dumps(body).encode() if body is not None else (b'' if method == 'POST' else None))
    req = urllib.request.Request(API + path, data=data, method=method, headers={'Authorization': 'Bearer ' + TOKEN, 'Content-Type': ctype})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        print('::error::Google Play answered', e.code, e.read().decode(errors='replace')[:1500])
        sys.exit(1)


base = f'/androidpublisher/v3/applications/{PKG}/edits'
edit = call('POST', base)['id']
lang = call('GET', f'{base}/{edit}/details').get('defaultLanguage', 'en-US')
now = call('GET', f'{base}/{edit}/tracks/production')
print('production now:', [(r.get('name'), r.get('status'), r.get('versionCodes')) for r in now.get('releases', [])])
top = max([int(c) for r in now.get('releases', []) for c in r.get('versionCodes', [])] or [0])
if int(CODE) <= top:
    print('::error::Version', CODE, 'is not newer than', top); sys.exit(1)
up = call('POST', f'/upload{base}/{edit}/bundles?uploadType=media', open(AAB, 'rb').read(), 'application/octet-stream', 900)
if str(up.get('versionCode')) != CODE:
    print('::error::Google read version', up.get('versionCode'), 'instead of', CODE); sys.exit(1)
call('PUT', f'{base}/{edit}/tracks/production', {'track': 'production', 'releases': [
    {'name': f'{CODE} ({NAME})', 'versionCodes': [CODE], 'status': 'completed', 'releaseNotes': [{'language': lang, 'text': NOTES}]}]})
call('POST', f'{base}/{edit}:commit')
print('sent to Google Play for review:', CODE, NAME, lang)
