# homelab-app-template

Starting point for an application deployed to the
[homelab](https://github.com/carleid-homelab/homelab) cluster. It ships a working placeholder, so
a repository created from this template deploys end to end before any application code exists.
That way a failure during setup is unambiguous: it is the plumbing, not your app.

## Creating an app

```bash
gh repo create carleid-homelab/my-app --template carleid-homelab/homelab-app-template --public
gh repo edit carleid-homelab/my-app --add-topic homelab-app
```

The topic is what puts the app in the cluster. ArgoCD's `ApplicationSet` adopts repositories in
this organisation that both contain a `deploy/` directory **and** carry the `homelab-app` topic.
GitHub does not copy topics to repositories created from a template, which is what keeps this
template itself undeployed.

Then replace the placeholder name:

```bash
sed -i 's/APP_NAME/my-app/g' deploy/*.yaml index.html
```

`APP_NAME` is not a valid Kubernetes object name, so forgetting this step fails loudly at sync
rather than deploying something unnamed.

Push, and within a few minutes the app is running in its own namespace, named after the
repository. ArgoCD creates that namespace, so nothing needs to exist beforehand.

## To expose it publicly

Uncomment the annotation in `deploy/service.yaml`:

```yaml
annotations:
  homelab.carleid.dev/domain: my-app.carleid.dev
```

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
`ghcr.io/carleid-homelab/<repo>:<sha>`, writes that exact tag into `deploy/deployment.yaml`, and
force-pushes the result to a **`deploy` branch**. ArgoCD tracks `deploy`, never `main`.

## Adapting your app

Replace the `Dockerfile` with your real build and check three things line up:

1. `containerPort` in `deploy/deployment.yaml` matches what your app listens on.
2. Both probe ports match it too. The template probes `/`; give them a real health path if you
   have one.
3. `targetPort` in `deploy/service.yaml` matches the container port. Leave `port: 80` alone unless
   you have a reason; callers address the Service, not the container.

Resource requests and limits are set low, sized for a single-node cluster. Raise them if your app
needs it, but keep the limits: one runaway pod on a single node takes everything with it.

## Gotchas

**Secrets go in via SealedSecrets**, sealed for this app's namespace. They are namespace-scoped
and name-scoped, so a blob sealed for another namespace will not decrypt here:

```bash
kubectl create secret generic my-app-secrets \
  --from-literal=key=value -n my-app \
  --dry-run=client -o yaml | kubeseal -o yaml > deploy/sealed-secret.yaml
```

**Deleting the repo does not delete the workload.** The ApplicationSet runs with
`applicationsSync: create-update`.

```bash
kubectl delete application my-app -n argocd
kubectl delete namespace my-app
```