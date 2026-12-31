# Deploy KuToDo

Start with the [Docker quick start](../README.md#docker). Run one instance per SQLite database. Use HTTPS for any non-local access, including on a LAN. Production session cookies require a secure connection.

## Network and storage

Compose publishes `127.0.0.1:4000` by default. Set `BIND_IP` and `PORT` independently to change the host address and port. For example, behind an HTTPS proxy:

```sh
BIND_IP=192.168.1.50 PORT=4100 docker compose up --build
```

To run without Compose, build the image and mount the same volume:

```sh
docker build -t kutodo .
docker run --rm -p 127.0.0.1:4000:4000 -v kutodo_tasks:/app/data kutodo
```

Migrations run at startup. Keep the `kutodo_tasks` volume across rebuilds and restarts. It contains the database at `/app/data/kutodo.db` and the private signing key at `/app/data/kutodo.db.secret_key_base`. Back up both securely using the [recovery procedure](../SECURITY.md).

If you set `SECRET_KEY_BASE`, keep the value consistent across deployments and back it up separately. Sessions last up to 14 days from login. When upgrading from a version that generated a temporary key at boot, users may need to sign in again.

## Hosted installations

Set these public values in the deployment environment before starting the service:

| Variable | What to publish |
| --- | --- |
| `KUTODO_OPERATOR` | Operator name |
| `KUTODO_CONTACT` | Monitored contact address |
| `KUTODO_SERVICE_DETAILS` | Effective dates, providers, processing locations, safeguards, legal bases, retention and complaint channels |

For the invite-only KuToDo installation, follow the [Luxembourg and Turkey review](compliance/invited-service.md) and adapt the [example settings](compliance/invited.env.example). For other installations, supply your own details. The default pages describe software behavior. Review the policy for your jurisdiction.

Validate the configuration before rollout. Include both Compose files when starting the service:

```sh
docker compose -f compose.yaml -f compose.hosted.yaml config --quiet
docker compose -f compose.yaml -f compose.hosted.yaml up --build -d
```

With the approved values exported and curl installed, run this check from the matching checkout. Replace the example origin with your HTTPS address:

```sh
MIX_ENV=test mix run --no-start scripts/check_notices.exs --origin https://your-host.example
```

Verify the published details and licence files. Review `/privacy` and `/terms` while signed out and from iOS Preferences on the selected server.

Before inviting users, follow the [release checklist](compliance/release-checklist.md), [account request procedure](compliance/retention-policy.md), [security guide](../SECURITY.md) and [third-party notices](../THIRD_PARTY_NOTICES.md).
