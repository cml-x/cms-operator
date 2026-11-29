{{- define "cms-operator.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
The name of the release's objects. Cluster-scoped objects (CRD aside) carry it too, so two
charts of the same kind never write over each other's roles.
*/}}
{{- define "cms-operator.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else if contains (include "cms-operator.name" .) .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name (include "cms-operator.name" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "cms-operator.serviceAccountName" -}}
{{- default (include "cms-operator.fullname" .) .Values.serviceAccount.name -}}
{{- end -}}

{{/* The selector of the Deployment: it cannot change once the Deployment exists. */}}
{{- define "cms-operator.selectorLabels" -}}
app.kubernetes.io/name: {{ include "cms-operator.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "cms-operator.labels" -}}
{{ include "cms-operator.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end -}}

{{- define "cms-operator.image" -}}
{{- printf "%s:%s" .Values.image.repository (default .Chart.AppVersion .Values.image.tag) -}}
{{- end -}}

{{/* A manifest of files/, as an object: the files keep the leading "---" of controller-gen. */}}
{{- define "cms-operator.file" -}}
{{- .root.Files.Get .path | trimPrefix "---\n" | fromYaml | toJson -}}
{{- end -}}
