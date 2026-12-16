# Shared hosting and production promotion contract

This example is a reusable development template, not an automatically deployed public site. Its own CI builds and smokes its local Compose gateway; it does not publish a production branch. Independent applications can adopt the following contract without duplicating the promotion workflow or sharing source repositories.

## App contract

- Keep `docker-compose.yml` useful for local development. Add `docker-compose.ingress.yml` for production: remove gateway host ports and attach only the gateway to the existing external application ingress network, using an explicit unique DNS alias. Keep data and application networks private.
- Keep the production Compose project name stable, distinct from each other app. Copy `.env.production.example` to ignored `.env.production` on the hosting machine and replace every placeholder. Never commit actual credentials.
- Compose services need health checks for readiness; use an app-owned public smoke test at `scripts/smoke-production.sh`. It receives an HTTPS origin as its first argument; base paths default to the template defaults. Optional flags allow the existing custom paths. Run it with Bash and Docker (no host Python needed); local CI can continue using the Python implementation directly.
- Production bootstrap and subsequent releases use explicit project, env file, and Compose file order.

```bash
docker compose --project-name example-project --env-file .env.production \
  -f docker-compose.yml -f docker-compose.ingress.yml up -d --build --wait
bash scripts/smoke-production.sh https://demo.example.com
```

The hosting platform registers the exact hostname and gateway alias, and publishes it through the shared edge. Applications must not create their own public tunnel, origin certificate or exposed router port.

## Reusable promotion workflow

In a deployable repository, keep all build, tests and smoke jobs owned by that application. Add a final job like this, substituting the immutable reviewed workflow commit SHA:

```yaml
  promote:
    needs: [smoke, deployment-tests]
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    permissions:
      contents: write
    uses: CadenScharpf/monorepo-example-project/.github/workflows/promote-production.yml@<REVIEWED_COMMIT_SHA>
    with:
      tested_sha: ${{ github.sha }}
```

Adjust `needs` to include every required check. No secrets or hosting credentials are passed. The workflow independently requires a trusted main-push context, an exact match between the tested SHA and checkout, and the current remote main tip before a normal fast-forward Git push. A stale run skips; a non-fast-forward production update fails. The main-tip check is immediately before the push, not an atomic transaction spanning both branch refs. Caller repository Actions permissions must allow the job's explicit contents-write scope and its branch protection must permit the intended fast-forward.

Update pinned references only after reviewing changes. Test the actual promotion shell logic using `python3 scripts/test-promotion.py`; this creates disposable Git refs and never touches real production. The template repository itself intentionally has no caller for the workflow because it is not registered for deployment.
