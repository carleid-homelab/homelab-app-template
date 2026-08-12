# homelab-app-template

Starting point for an application deployed to the
[homelab](https://github.com/carleid-homelab/homelab) cluster. Ships a working
placeholder, so a repository created from this template deploys end to end before any
application code exists.

## Creating an app

```bash
gh repo create carleid-homelab/my-app --template carleid-homelab/homelab-app-template --public
gh repo edit carleid-homelab/my-app --add-topic homelab-app
```

The topic is what puts the app in the cluster. ArgoCD's `ApplicationSet` adopts repositories
in this organisation that both contain a `deploy/` directory **and** carry the `homelab-app`
topic. GitHub does not copy topics to repositories created from a template, which is what
keeps this template itself undeployed.

Then replace the placeholder name:

```bash
sed -i 's/APP_NAME/my-app/g' deploy/*.yaml index.html
```

`APP_NAME` is not a valid Kubernetes object name, so forgetting this step fails loudly at
sync rather than deploying something unnamed.

Push, and within a few minutes the app is running in its own namespace.

## To expose it publicly

Uncomment the annotation in `deploy/service.yaml`:

```yaml
annotations:
  homelab.carleid.dev/domain: my-app.carleid.dev
```

`homelab-operator` watches for it and maintains the matching cloudflared ingress rule, then
rolls the tunnel. Nothing else to configure — no ingress object, no DNS record, no firewall
rule. Leave it commented for services that should only be reachable from inside the cluster.

## What's here

```
Dockerfile                    placeholder image; replace with your build
index.html                    placeholder page served by it
deploy/deployment.yaml        Deployment, image tag managed by CI
deploy/service.yaml           Service, with the tunnel annotation commented out
.github/workflows/build.yml   build, push to GHCR, publish to the deploy branch
```

## How deployment works

On every push to `main`, CI builds the image, pushes it to
`ghcr.io/carleid-homelab/<repo>:<sha>`, writes that exact tag into
`deploy/deployment.yaml`, and force-pushes the result to a **`deploy` branch**. ArgoCD tracks
`deploy`, never `main`.

Two consequences worth knowing:

- **`main` never receives bot commits**, so your clone is never left behind after a push.
- **`deploy` is build output that happens to live in git.** It is regenerated from `main` on
  every run. Never edit or commit to it.

Pinning the commit SHA rather than `:latest` is what makes ArgoCD notice a new build at all —
a moving tag leaves the manifest unchanged, so nothing syncs.

## Gotchas

**Repository names must be lowercase.** The workflow derives its image path from
`${{ github.repository }}`, and GHCR rejects uppercase.

**The GHCR package starts private.** After the first successful build, set it public at
`github.com/orgs/carleid-homelab/packages` → the package → Package settings → Change
visibility. Otherwise the cluster cannot pull it and pods sit in `ImagePullBackOff`. Public
packages are also exempt from the free storage quota.

**Ports are set for the placeholder** (80, matching nginx). If your app listens elsewhere,
update `containerPort`, both probes, and `targetPort` in `deploy/`.

**Secrets go in via SealedSecrets**, sealed for this app's namespace. They are
namespace-and-name scoped, so a blob sealed for another namespace will not decrypt here:

```bash
kubectl create secret generic my-app-secrets \
  --from-literal=key=value -n my-app \
  --dry-run=client -o yaml | kubeseal -o yaml > deploy/sealed-secret.yaml
```
