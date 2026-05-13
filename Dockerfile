# syntax=docker/dockerfile:1.7
# Multi-stage build: heavy downloads happen in the builder; runtime is slim.
# Runtime is fully offline — every tool and plugin is cached at build time.

ARG TOFU_VERSION=1.8.5
ARG TFLINT_VERSION=0.54.0
ARG CONFTEST_VERSION=0.56.0
ARG MOTO_VERSION=5.0.20
ARG CHECKOV_VERSION=3.2.334
ARG AWS_PROVIDER_VERSION="~> 5.70"
ARG TFLINT_AWS_RULESET_VERSION=0.32.0

# ---------- builder ----------
FROM python:3.12-slim-bookworm AS builder

ARG TOFU_VERSION
ARG TFLINT_VERSION
ARG CONFTEST_VERSION
ARG MOTO_VERSION
ARG CHECKOV_VERSION
ARG AWS_PROVIDER_VERSION
ARG TARGETARCH

ENV PIP_NO_CACHE_DIR=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    TF_PLUGIN_CACHE_DIR=/opt/tofu/plugin-cache \
    TF_CLI_CONFIG_FILE=/etc/terraformrc

# TARGETARCH must be set by buildx; fail loud if it isn't.
RUN test -n "${TARGETARCH}" || (echo "ERROR: TARGETARCH not set; use 'docker buildx build'" && exit 1)

RUN apt-get update && apt-get install -y --no-install-recommends \
        curl ca-certificates unzip \
    && rm -rf /var/lib/apt/lists/*

# OpenTofu
RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) TOFU_ARCH=amd64 ;; \
      arm64) TOFU_ARCH=arm64 ;; \
      *) echo "unsupported arch ${TARGETARCH}" && exit 1 ;; \
    esac; \
    curl -fsSL -o /tmp/tofu.zip \
      "https://github.com/opentofu/opentofu/releases/download/v${TOFU_VERSION}/tofu_${TOFU_VERSION}_linux_${TOFU_ARCH}.zip"; \
    unzip -q /tmp/tofu.zip -d /usr/local/bin tofu; \
    chmod +x /usr/local/bin/tofu; \
    rm /tmp/tofu.zip

# tflint
RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) TFLINT_ARCH=linux_amd64 ;; \
      arm64) TFLINT_ARCH=linux_arm64 ;; \
    esac; \
    curl -fsSL -o /tmp/tflint.zip \
      "https://github.com/terraform-linters/tflint/releases/download/v${TFLINT_VERSION}/tflint_${TFLINT_ARCH}.zip"; \
    unzip -q /tmp/tflint.zip -d /usr/local/bin; \
    chmod +x /usr/local/bin/tflint; \
    rm /tmp/tflint.zip

# conftest
RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) CONFTEST_ARCH=x86_64 ;; \
      arm64) CONFTEST_ARCH=arm64 ;; \
    esac; \
    curl -fsSL -o /tmp/conftest.tgz \
      "https://github.com/open-policy-agent/conftest/releases/download/v${CONFTEST_VERSION}/conftest_${CONFTEST_VERSION}_Linux_${CONFTEST_ARCH}.tar.gz"; \
    tar -xzf /tmp/conftest.tgz -C /usr/local/bin conftest; \
    chmod +x /usr/local/bin/conftest; \
    rm /tmp/conftest.tgz

# Python tools — pin werkzeug <3 because moto 5.0.20 has a hard conflict with werkzeug 3.x.
RUN set -eux; \
    pip install \
      "moto[server]==${MOTO_VERSION}" \
      "checkov==${CHECKOV_VERSION}" \
      "flask>=2.3,<4" \
      "flask-cors>=4.0" \
      "werkzeug<3.0"; \
    { find /usr/local/lib/python3.12/site-packages -type d \( -name __pycache__ -o -name tests -o -name test \) -exec rm -rf {} + 2>/dev/null || true; }; \
    find /usr/local/lib/python3.12/site-packages -name "*.pyc" -delete

# Pre-cache the AWS provider in a plain filesystem mirror layout.
# Step 1: use a temporary config with only plugin_cache_dir to pull the provider.
# Step 2: reshape the cache into a filesystem_mirror that works fully offline
#         (plugin_cache_dir alone still hits the registry for discovery).
ENV TOFU_MIRROR=/opt/tofu/providers
RUN mkdir -p ${TF_PLUGIN_CACHE_DIR} ${TOFU_MIRROR} && \
    printf 'plugin_cache_dir = "%s"\ndisable_checkpoint = true\n' "${TF_PLUGIN_CACHE_DIR}" > /tmp/cli-bootstrap && \
    mkdir -p /tmp/provider-cache && cd /tmp/provider-cache && \
    printf 'terraform {\n  required_providers {\n    aws     = { source = "hashicorp/aws", version = "%s" }\n    archive = { source = "hashicorp/archive", version = "~> 2.4" }\n    random  = { source = "hashicorp/random", version = "~> 3.6" }\n  }\n}\nprovider "aws" {\n  region                      = "us-east-2"\n  access_key                  = "test"\n  secret_key                  = "test"\n  skip_credentials_validation = true\n  skip_requesting_account_id  = true\n  skip_metadata_api_check     = true\n}\n' "${AWS_PROVIDER_VERSION}" > main.tf && \
    TF_CLI_CONFIG_FILE=/tmp/cli-bootstrap tofu init -input=false -backend=false && \
    cd / && rm -rf /tmp/provider-cache /tmp/cli-bootstrap && \
    # Move (not copy) plugin cache contents into the mirror to avoid duplication.
    # filesystem_mirror layout == plugin_cache layout, so a straight mv works.
    mv ${TF_PLUGIN_CACHE_DIR}/* ${TOFU_MIRROR}/ && \
    rmdir ${TF_PLUGIN_CACHE_DIR}

# Write the real .terraformrc that points tofu at the filesystem mirror and
# explicitly excludes the public registry so offline runs never attempt DNS.
RUN printf 'provider_installation {\n  filesystem_mirror {\n    path    = "%s"\n    include = ["*/*"]\n  }\n  direct {\n    exclude = ["*/*"]\n  }\n}\ndisable_checkpoint = true\n' "${TOFU_MIRROR}" > ${TF_CLI_CONFIG_FILE}

# Pre-cache tflint plugins — fail the build if the AWS ruleset can't be installed.
# tflint honors TFLINT_PLUGIN_DIR if set, otherwise uses ~/.tflint.d/plugins.
# We force a stable cache location so the runtime stage can COPY it deterministically.
ENV TFLINT_PLUGIN_DIR=/opt/tflint/plugins
COPY .tflint.hcl /etc/tflint.hcl
RUN mkdir -p ${TFLINT_PLUGIN_DIR} && \
    TFLINT_CONFIG_FILE=/etc/tflint.hcl tflint --init && \
    ls -la ${TFLINT_PLUGIN_DIR}

# ---------- runtime ----------
FROM python:3.12-slim-bookworm AS runtime

ARG TOFU_VERSION
ARG TFLINT_VERSION
ARG CONFTEST_VERSION
ARG MOTO_VERSION
ARG CHECKOV_VERSION

# Identify the image contents so consumers can inspect what they're running.
LABEL org.opencontainers.image.title="tofu-test" \
      org.opencontainers.image.description="Offline OpenTofu testing stack (moto + checkov + tflint + conftest)" \
      org.opencontainers.image.licenses="Apache-2.0 AND MPL-2.0" \
      tofu.version="${TOFU_VERSION}" \
      tflint.version="${TFLINT_VERSION}" \
      conftest.version="${CONFTEST_VERSION}" \
      moto.version="${MOTO_VERSION}" \
      checkov.version="${CHECKOV_VERSION}"

ENV DEBIAN_FRONTEND=noninteractive \
    AWS_DEFAULT_REGION=us-east-2 \
    AWS_ACCESS_KEY_ID=test \
    AWS_SECRET_ACCESS_KEY=test \
    MOTO_ENDPOINT=http://localhost:5000 \
    TF_IN_AUTOMATION=1 \
    TF_PLUGIN_CACHE_DIR=/opt/tofu/plugin-cache \
    TF_CLI_CONFIG_FILE=/etc/terraformrc \
    TFLINT_PLUGIN_DIR=/opt/tflint/plugins \
    BC_SKIP_MAPPING=true \
    CHECKOV_RUN_METADATA_EXTRACTION_DISABLED=true \
    PYTHONDONTWRITEBYTECODE=1

# Runtime-only deps. No curl/unzip/build tools.
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates jq bash procps \
    && rm -rf /var/lib/apt/lists/*

# Binaries + caches + python site-packages from the builder.
COPY --from=builder /usr/local/bin/tofu      /usr/local/bin/tofu
COPY --from=builder /usr/local/bin/tflint    /usr/local/bin/tflint
COPY --from=builder /usr/local/bin/conftest  /usr/local/bin/conftest
COPY --from=builder /usr/local/lib/python3.12/site-packages /usr/local/lib/python3.12/site-packages
COPY --from=builder /usr/local/bin/moto_server /usr/local/bin/moto_server
COPY --from=builder /usr/local/bin/checkov     /usr/local/bin/checkov
COPY --from=builder /opt/tofu                /opt/tofu
COPY --from=builder /opt/tflint              /opt/tflint
COPY --from=builder /etc/terraformrc         /etc/terraformrc
COPY --from=builder /etc/tflint.hcl          /etc/tflint.hcl

WORKDIR /work

COPY scripts/ /usr/local/share/tofu-test/scripts/
RUN chmod +x /usr/local/share/tofu-test/scripts/*.sh && \
    ln -s /usr/local/share/tofu-test/scripts/run-tests.sh    /usr/local/bin/run-tests && \
    ln -s /usr/local/share/tofu-test/scripts/start-moto.sh   /usr/local/bin/start-moto && \
    ln -s /usr/local/share/tofu-test/scripts/stop-moto.sh    /usr/local/bin/stop-moto && \
    ln -s /usr/local/share/tofu-test/scripts/reset-moto.sh   /usr/local/bin/reset-moto && \
    ln -s /usr/local/share/tofu-test/scripts/new-module.sh   /usr/local/bin/new-module

ENTRYPOINT ["/usr/local/share/tofu-test/scripts/entrypoint.sh"]
CMD ["run-tests"]
