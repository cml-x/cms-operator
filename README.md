# cms-operator

The operator of CMS, the Camel Messaging Service. It runs Kafka clusters on the CMS broker and
manages their users and topics, as resources of the group `messaging.camelx.io`: `Cluster`,
`User`, `Topic`. Each resource reports its lifecycle in its status: a condition per step, its
phase, the objects it created and the Secrets holding its credentials.

```bash
helm install cms-operator oci://ghcr.io/cml-x/charts/cms-operator \
  --version 0.1.0 --namespace cms-operator-system --create-namespace
```

Nothing has to be set: the chart installs the CRDs, the operator and its rights, with the image
of the operator its CRDs come from. The operator acts in every namespace of the cluster.

Install it **once per Kubernetes cluster**. Two releases, in two namespaces, would each elect an
operator, and both would act on the same resources.

## What the cluster needs

| | |
|---|---|
| Kubernetes | 1.29 or later: the CRDs validate their spec with CEL rules |
| NetworkPolicies | a CNI that enforces them (Calico, Cilium…). While a cluster with SCRAM creates its administrator, a temporary broker listens without authentication, and only a NetworkPolicy keeps it to the operator's namespace |
| cert-manager | only for a `Cluster` whose certificate comes from an `issuerRef`. Without it, such a cluster says so in its `TLSReady` condition, and the others run |
| a StorageClass | only for the `file` storage on a claim the operator creates |

## Values

| Value | Default | |
|---|---|---|
| `image.repository` | `ghcr.io/cml-x/messaging-operator` | |
| `image.tag` | the chart's `appVersion` | another tag runs the operator against CRDs of another version |
| `imagePullSecrets` | `[]` | the image is public |
| `crds.install` | `true` | installs and upgrades the CRDs with the release |
| `crds.keep` | `true` | keeps the CRDs on uninstall, see below |
| `replicas` | `1` | more gives standbys: one operator works at a time |
| `rbac.aggregateToDefaultRoles` | `true` | the rights on CMS resources join the roles `admin`, `edit` and `view` |
| `logging.level` | `info` | `debug`, `info` or `error` |
| `logging.format` | `json` | `json` or `console` |
| `metrics.enabled` | `true` | HTTPS on `metrics.port` (8443), for tokens allowed by the ClusterRole `<name>-metrics-reader` |
| `metrics.serviceMonitor.enabled` | `false` | needs the Prometheus operator |
| `metrics.networkPolicy.enabled` | `false` | admits scrapes only from namespaces with `metrics.networkPolicy.namespaceLabels` |
| `resources` | 10m / 64Mi, up to 500m / 128Mi | |
| `extraArgs`, `extraEnv` | `[]` | |
| `serviceAccount`, `podAnnotations`, `podLabels`, `priorityClassName`, `nodeSelector`, `tolerations`, `affinity`, `topologySpreadConstraints` | | as usual |

## The CRDs

They are templates, not files of `crds/`: Helm installs `crds/` once and never upgrades it, and
these CRDs change with the operator. `helm upgrade` upgrades them.

`helm uninstall` leaves them, with `helm.sh/resource-policy: keep`. Deleting a CRD deletes every
resource of its kind in every namespace, and with a `Cluster` its brokers. To remove them too,
once no `Cluster` is left:

```bash
kubectl delete crd clusters.messaging.camelx.io users.messaging.camelx.io \
  topics.messaging.camelx.io usergroups.messaging.camelx.io
```

## A first cluster

```yaml
apiVersion: messaging.camelx.io/v1alpha1
kind: Cluster
metadata:
  name: events
spec:
  image: ghcr.io/cml-x/nisshi:98709749-1795931573
  storage:
    file:
      volume:
        claim:
          size: 20Gi
```

`kubectl get clusters.messaging.camelx.io -A -o wide` follows it from `Provisioning` to `Ready`.
The examples on S3 and PostgreSQL, and every field, are in the operator's repository:
`config/samples/` and `docs/lifecycle.md`.

## From the install.yaml of the operator's pipeline

A cluster where the operator was installed with `dist/install.yaml` has its CRDs, which Helm
refuses to take over as they are. Remove the operator, keep the CRDs and the resources, and hand
the CRDs to the release:

```bash
kubectl delete deploy,sa,svc,role,rolebinding -n messaging-operator-system --all
kubectl delete clusterrole,clusterrolebinding -l app.kubernetes.io/name=messaging-operator
kubectl delete clusterrole messaging-operator-manager-role messaging-operator-metrics-auth-role \
  messaging-operator-metrics-reader
kubectl delete clusterrolebinding messaging-operator-metrics-auth-rolebinding
for crd in clusters users topics usergroups; do
  kubectl label crd "$crd.messaging.camelx.io" app.kubernetes.io/managed-by=Helm --overwrite
  kubectl annotate crd "$crd.messaging.camelx.io" --overwrite \
    meta.helm.sh/release-name=cms-operator meta.helm.sh/release-namespace=cms-operator-system
done
helm install cms-operator oci://ghcr.io/cml-x/charts/cms-operator \
  --version 0.1.0 --namespace cms-operator-system --create-namespace
kubectl delete namespace messaging-operator-system
```

The brokers keep running while no operator is there; the new one takes the resources over as
they stand. Never delete the CRDs on the way.

## A new version of the operator

The CRDs and the role of the operator come from its repository, from the commit whose image the
chart runs:

```bash
scripts/sync-from-operator.sh ../../operators/messaging-operator   # appVersion = its short sha
scripts/sync-from-operator.sh ../../operators/messaging-operator v0.2.0
```

The script copies `config/crd/bases/` to `files/crds/` and `config/rbac/role.yaml` to
`files/manager-role.yaml`, and sets `appVersion`. Bump `version` in `Chart.yaml`, then tag.

## Releasing

```bash
git tag v0.1.0 && git push origin v0.1.0
```

The workflow refuses a tag that disagrees with `Chart.yaml`, and pushes to
`ghcr.io/cml-x/charts`. Every push and pull request lints the chart with each value set of `ci/`
and checks what it renders against the Kubernetes schemas.
