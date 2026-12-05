#!/bin/sh
# Container start: warn if Claude Code (the default AI provider) has no login, then serve.
set -e
# The app strips ANTHROPIC_API_KEY/AUTH_TOKEN before running claude, so check the login without them.
if [ -z "$CLAUDE_CODE_OAUTH_TOKEN" ] && ! env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN claude auth status >/dev/null 2>&1; then
  echo "Claude Code is not logged in. Run: docker compose exec pathly claude auth login"
fi
exec "$@"
