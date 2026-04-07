name: Sync main hotfixes to acc

on:
  push:
    branches:
      - main

jobs:
  sync:
    name: Create PR to merge main into acc
    runs-on: ubuntu-latest
    permissions:
      contents: write
      pull-requests: write

    steps:
      - name: Checkout repository
        uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Check if main has commits not in acc
        id: check
        run: |
          AHEAD_COUNT=$(git rev-list --count origin/acc..origin/main)
          if [ "$AHEAD_COUNT" -eq 0 ]; then
            echo "main has no commits ahead of acc. Nothing to sync."
            echo "needs_sync=false" >> "$GITHUB_OUTPUT"
          else
            echo "main is $AHEAD_COUNT commit(s) ahead of acc. Sync needed."
            echo "needs_sync=true" >> "$GITHUB_OUTPUT"
          fi

      - name: Create pull request
        if: steps.check.outputs.needs_sync == 'true'
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: |
          # Check if a sync PR already exists
          EXISTING_PR=$(gh pr list --base acc --head main --state open --json number --jq '.[0].number' 2>/dev/null || true)
          if [ -n "$EXISTING_PR" ]; then
            echo "Sync PR #${EXISTING_PR} already exists. Skipping creation."
            exit 0
          fi
          gh pr create \
            --base acc \
            --head main \
            --title "sync: merge main hotfixes into acc" \
            --body "Automated PR to sync hotfix changes from \`main\` back into \`acc\`."
          echo "Sync PR created successfully."
