#!/usr/bin/env bash
# Point THIS terminal at the local AWS Emulator instead of your real AWS account.
# Use it in its own terminal tab:   source emulator/env.sh
# Close that tab when the rehearsal is done so it can never touch real AWS by mistake.
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_PROFILE
export AWS_ENDPOINT_URL=https://127.0.0.1:9297
export AWS_SHARED_CREDENTIALS_FILE="$HOME/.aws/emulator/9297/emulator_credentials"
export AWS_CONFIG_FILE="$HOME/.aws/emulator/9297/config"
export AWS_CA_BUNDLE="$HOME/.aws/emulator/9297/ca.pem"
export AWS_REGION=us-east-1
export AWS_EC2_METADATA_DISABLED=true
export AWS_DISABLE_HOST_PREFIX_INJECTION=true
export TF_DATA_DIR=.terraform-emulator
echo "Emulator mode. Checking identity (account must be 000000000000):"
aws sts get-caller-identity
