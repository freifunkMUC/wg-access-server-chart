{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "wg-access-server.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "wg-access-server.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "wg-access-server.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "wg-access-server.labels" -}}
helm.sh/chart: {{ include "wg-access-server.chart" . }}
{{ include "wg-access-server.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/*
Selector labels
*/}}
{{- define "wg-access-server.selectorLabels" -}}
app: {{ include "wg-access-server.name" . }}
app.kubernetes.io/name: {{ include "wg-access-server.name" . }}
app.kubernetes.io/instance: {{ include "wg-access-server.name" . }}
{{- end -}}

{{/*
Create the name of the service account to use
*/}}
{{- define "wg-access-server.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
    {{ default (include "wg-access-server.fullname" .) .Values.serviceAccount.name }}
{{- else -}}
    {{ default "default" .Values.serviceAccount.name }}
{{- end -}}
{{- end -}}

{{/*
The admin password. The former default is refused too: --reuse-values carries it over from an older release.
*/}}
{{- define "wg-access-server.adminPassword" -}}
{{- $password := toString (default "" .Values.web.config.adminPassword) -}}
{{- if not $password -}}
{{- fail "web.config.adminPassword is required: set it, use web.config.existingSecret, or set web.config.basicAuthEnabled to false" -}}
{{- else if eq $password "admin" -}}
{{- fail "web.config.adminPassword must not be \"admin\", the former default of this chart" -}}
{{- end -}}
{{- $password -}}
{{- end -}}

{{/*
The WireGuard private key. The key older charts shipped as default is public and refused (compared by SHA-256).
*/}}
{{- define "wg-access-server.privateKey" -}}
{{- $key := trim (toString (default "" .Values.wireguard.config.privateKey)) -}}
{{- if not $key -}}
{{- fail "wireguard.config.privateKey is required: generate one with `wg genkey`, or use wireguard.config.existingSecret" -}}
{{- else if eq (sha256sum $key) "ef6d4db746e33fce98912269d6fc193f217f435621c9e3e0e4888e7d65067903" -}}
{{- fail "wireguard.config.privateKey is the published default of older charts: generate an own key with `wg genkey`" -}}
{{- end -}}
{{- $key -}}
{{- end -}}


{{/*
Return PostgreSQL Connection Secret Name
*/}}
{{- define "wg-access-server.storageConnectionSecretName" -}}
{{- if .Values.storage.existingSecret -}}
    {{- .Values.storage.existingSecret -}}
{{- else -}}
    {{- include "wg-access-server.name" . -}}
{{- end -}}
{{- end -}}


{{/*
Return Web Config Secret Name
*/}}
{{- define "wg-access-server.webConfigSecretName" -}}
{{- if .Values.web.config.existingSecret -}}
    {{- .Values.web.config.existingSecret -}}
{{- else -}}
    {{- include "wg-access-server.name" . -}}
{{- end -}}
{{- end -}}


{{/*
Return WireGuard Config Secret Name
*/}}
{{- define "wg-access-server.wireguardConfigSecretName" -}}
{{- if .Values.wireguard.config.existingSecret -}}
    {{- .Values.wireguard.config.existingSecret -}}
{{- else -}}
    {{- include "wg-access-server.name" . -}}
{{- end -}}
{{- end -}}


{{/*
Return WireGuard secretConfig Secret Name
*/}}
{{- define "wg-access-server.secretConfigSecretName" -}}
{{- if .Values.secretConfig.existingSecret -}}
    {{- .Values.secretConfig.existingSecret -}}
{{- else -}}
    {{- include "wg-access-server.name" . -}}
{{- end -}}
{{- end -}}
