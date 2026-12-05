# Automated Deployment Troubleshooting

## One-command recovery

Run this from the repository root in AWS CloudShell or another Bash environment:

```bash
bash scripts/diagnose.sh --deploy
```

The script checks the required local tools and AWS identity, then starts the
normal deployment without pausing for intermediate input. Deployment creates
or reuses the application resources, enables DynamoDB TTL, and reports the AWS
CLI error if an operation cannot complete.

The default region is `ap-south-1`. To deploy to a different region:

```bash
AWS_REGION=us-east-1 bash scripts/diagnose.sh --deploy
```

Changing regions creates or uses a separate set of AWS resources.

For checks without deploying:

```bash
bash scripts/diagnose.sh
```

## What the automation handles

- Checks AWS CLI, Node.js/npm, Python, Git, `zip`, and `timeout`.
- Confirms that AWS credentials can identify the account in the deployment
  region.
- Runs the existing idempotent deployment when preflight passes.
- Prints AWS service errors directly when resource creation or updates fail.
- Re-running the command is safe for resources the deployment script creates
  or reuses.

## Limits that require account access

The automation does not install system packages, write AWS credentials, change
IAM policies, bypass organization controls, or switch regions automatically.
Those changes can grant access, expose credentials, incur costs, or deploy
resources to the wrong account. AWS credentials with the permissions required
by the deployment must already be configured.

If preflight reports invalid credentials, configure the intended AWS identity
in the environment running the script. If deployment reports `AccessDenied`,
an AWS administrator must grant the specific denied action for the deployment
resources. Do not attach broad administrator or `*` policies as a workaround.
Once the access issue is resolved, rerun the same one-command recovery above.

## Deployment output

The deployment command exits with a non-zero status on a failed prerequisite
or AWS operation and prints the relevant error. It does not create test
resources as a permission probe or suppress AWS service errors.

For implementation details, see [AUTO_DEPLOY_GUIDE.md](AUTO_DEPLOY_GUIDE.md)
and [DEPLOY_CHEATSHEET.md](DEPLOY_CHEATSHEET.md).
