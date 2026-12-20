# offlineimap pythonfile: Gmail OAuth2 access tokens via bin/gmail-oauth2.
# Uses oauth2_access_token_eval (evaluated per connection) instead of
# oauth2_refresh_token, whose token cache in offlineimap 8.0.3 sends
# "Bearer None" on every connection after the first.

import os
import subprocess


def gmail_token(email):
  return subprocess.check_output(
    [os.path.expanduser('~/.dotfiles/bin/gmail-oauth2'), 'token', email], text=True).strip()
