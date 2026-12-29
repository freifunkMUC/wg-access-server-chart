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
The admin password. The former default is refused too: --reuse-values carries it over from an older release.
*/}}
{{- define "wg-access-server.adminPassword" -}}
{{- $raw := default "" .Values.web.config.adminPassword -}}
{{- $password := toString $raw -}}
{{- /* a number in a values file arrives as a float, which from 1000000 on would be written as 1.234567e+06 */ -}}
{{- if and (kindIs "float64" $raw) (contains "e+" $password) -}}
{{- if or (ne (floor $raw) $raw) (ge $raw 9007199254740992.0) (le $raw -9007199254740992.0) -}}
{{- fail "web.config.adminPassword is a number which cannot be kept as written: put it in quotes" -}}
{{- end -}}
{{- $password = printf "%.0f" $raw -}}
{{- end -}}
{{- if not $password -}}
{{- fail "web.config.adminPassword is required: set it, use web.config.existingSecret, or set web.config.basicAuthEnabled to false if another login such as OIDC is configured" -}}
{{- else if eq $password "admin" -}}
{{- fail "web.config.adminPassword must not be \"admin\", the former default of this chart" -}}
{{- end -}}
{{- $password -}}
{{- end -}}

{{/*
The WireGuard private key. The key older charts shipped as default is public and refused. Compared is the SHA-256 of
the first 42 characters: the 43rd carries two unused bits, so the same key has several spellings.
*/}}
{{- define "wg-access-server.privateKey" -}}
{{- $key := regexReplaceAll "\\s" (toString (default "" .Values.wireguard.config.privateKey)) "" -}}
{{- if not $key -}}
{{- fail "wireguard.config.privateKey is required: generate one with `wg genkey`, or use wireguard.config.existingSecret" -}}
{{- else if not (regexMatch "^[A-Za-z0-9+/]{43}=$" $key) -}}
{{- fail "wireguard.config.privateKey is not a WireGuard key: generate one with `wg genkey`" -}}
{{- else if eq (sha256sum (substr 0 42 $key)) "42a1ee0052ded9f4fa235d42fd5702dedb69c60be7f977b1f6bae32d8cbfb0f9" -}}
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
