#!/bin/sh
# Container start: warn if Claude Code (the default AI provider) has no login, then serve.
set -e
if [ -z "$CLAUDE_CODE_OAUTH_TOKEN" ] && ! claude auth status >/dev/null 2>&1; then
  echo "Claude Code is not logged in. Run: docker compose exec pathly claude auth login"
fi
exec "$@"
