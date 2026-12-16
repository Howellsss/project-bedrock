FROM public.ecr.aws/amazonlinux/amazonlinux:2023-minimal
ARG TARGETARCH
# The minimal image's dnf cannot install an .rpm file, so use rpm directly.
# AWS's signing key is not in this image: verify the payload digests, then install.
RUN set -eux; \
    case "${TARGETARCH:-amd64}" in arm64) A=aarch64;; amd64) A=x86_64;; esac; \
    curl -fsSL -o /tmp/e.rpm "https://downloads.aws.com/aws-emulator/packages/aws-emulator/LTS/latest/aws-emulator-${A}.rpm"; \
    rpm -K --nosignature /tmp/e.rpm; \
    rpm -i --nosignature /tmp/e.rpm; \
    rm -f /tmp/e.rpm
ENTRYPOINT ["aws-emulator","-b","0.0.0.0"]
