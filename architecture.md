# How Simulith works

A short tour of what runs where, what Simulith needs from your machine, and how a request flows through it. Written for developers and evaluators; for operation-level coverage see the [compatibility matrix](compatibility-matrix.md).

> Diagrams use [Mermaid](https://mermaid.js.org/) and render on GitHub.

## In one paragraph

Simulith is a **free local AWS service emulator**. One binary listens on a single port (default `4566`) and speaks the same HTTP protocols as AWS, so the AWS CLI, AWS SDKs, Terraform and the Serverless Framework work by pointing them at a local endpoint. State is kept in one local SQLite file. Nothing is sent to AWS and no AWS account is needed.

## What runs where

```mermaid
flowchart LR
    subgraph Dev["Your machine or CI"]
        CLI["AWS CLI / SDKs"]
        TF["Terraform / Serverless"]
        APP["Your application"]
        BROWSER["Browser"]
    end

    subgraph Simulith["Simulith"]
        RT["Runtime<br/>:4566"]
        CON["Console (optional)<br/>:8080"]
        DB[("SQLite<br/>state file")]
    end

    subgraph Host["Local resources"]
        DOCKER["Docker<br/>(EC2 sessions, RDS)"]
        LANG["node / python3 / java<br/>(Lambda)"]
    end

    CLI --> RT
    TF --> RT
    APP --> RT
    BROWSER --> CON
    CON --> RT
    RT --> DB
    RT --> DOCKER
    RT --> LANG
```

| Piece | What it is | Required? |
| --- | --- | --- |
| **Runtime** | The `simulith` binary (or Docker image). Serves the AWS-compatible API, stores state, runs background work | Yes |
| **State file** | A single SQLite database, default `./.simulith/state.db` (a Docker volume in the compose files) | Created automatically |
| **Console** | Optional web UI with one panel per service, a request inspector and a verify view. See [console.md](console.md) | No |
| **Docker** | Used for EC2 instances with SSH / Session Manager and for RDS databases | Only for those services |
| **node / python3 / java** | Used to run Lambda function code on your machine | Only for Lambda invokes |

If Docker or a language runtime is missing, the services that need it report a clear error; everything else keeps working.

## How a request flows

```mermaid
flowchart TD
    REQ["Request on :4566"] --> REC["Request recorder<br/>(feeds the Console inspector)"]
    REC --> ROUTE{"Which protocol?"}
    ROUTE -->|"REST paths<br/>(S3, Lambda, API Gateway,<br/>Route 53, CloudFront, Cognito)"| REST["REST service handler"]
    ROUTE -->|"POST with X-Amz-Target<br/>(DynamoDB, SSM, KMS, ...)"| JSON["AWS JSON handler"]
    ROUTE -->|"POST with Action=<br/>(EC2, IAM, SNS, SQS, ...)"| QUERY["AWS Query handler"]
    REST --> SVC["Service logic"]
    JSON --> SVC
    QUERY --> SVC
    SVC --> DB[("SQLite")]
    SVC --> RESP["AWS-shaped response<br/>or AWS error code"]
```

1. Your client sends a normal AWS request (signed with SigV4 or not).
2. Simulith identifies the protocol and the service from the path, headers and body.
3. The service handler validates the input, reads or writes state, and returns a response in the **same shape and error codes** AWS uses.
4. Requests are recorded so you can replay and inspect them in the Console or through the [admin API](admin-api.md).

By default Simulith accepts any credentials. Signature validation can be turned on (`validate_signatures` in the configuration file, or `SIMULITH_VALIDATE_SIGV4`) if you want to exercise SigV4 failures.

## Services that talk to each other

Some behavior spans services, as it does in AWS:

```mermaid
flowchart LR
    S3 -->|event notifications| LAMBDA["Lambda"]
    S3 -->|event notifications| SNS
    SNS -->|fan-out| SQS
    SNS -->|fan-out| LAMBDA
    EVB["EventBridge"] -->|targets, schedules| LAMBDA
    COG["Cognito"] -->|triggers| LAMBDA
    APIGW["API Gateway"] -->|proxy| LAMBDA
    SQS -->|event source mapping| LAMBDA
    DDB["DynamoDB Streams"] -->|event source mapping| LAMBDA
    ALARM["CloudWatch alarms"] -->|actions| SNS
    CFN["CloudFormation"] -->|creates| OTHER["Other services' resources"]
    ASG["Auto Scaling"] --> EC2
```

Background workers handle the asynchronous parts (event source mappings, EventBridge schedules) while the runtime is up.

## Persistence

All services share one SQLite file, so data survives restarts. Use `simulith reset` to wipe it, `simulith seed` to load sample data, and `simulith snapshot` to export or import state. See [persistence.md](persistence.md), [seed.md](seed.md) and [snapshot.md](snapshot.md).

## How compatibility is measured

Simulith does not just claim to match AWS. The `simulith verify` command runs scenarios per service and, when you provide AWS credentials, compares the results with the real service.

```mermaid
flowchart LR
    V["simulith verify &lt;service&gt;"] --> SIM["Run against Simulith"]
    V -. "optional" .-> AWS["Run against real AWS"]
    SIM --> CMP["Normalize and compare"]
    AWS --> CMP
    CMP --> REPORT["JSON report"]
    REPORT --> MATRIX["Compatibility matrix"]
```

- With `--skip-aws`, `verify` runs a Simulith-only smoke test and needs no AWS credentials. This is what the project's CI runs. **260/262** in the verify-depth table is scenario coverage, not proof the response matches AWS.
- The [compatibility matrix](compatibility-matrix.md) lists every supported operation and whether a verify scenario exists. Recorded full-parity results are in [compatibility.md](compatibility.md).

## Running it

| Mode | How | More |
| --- | --- | --- |
| Local binary | `simulith start` | [quickstart.md](quickstart.md) |
| Docker | `docker run --rm -p 4566:4566 -v simulith-data:/app/.simulith simulith/simulith:latest` | [docker.md](docker.md) |
| Docker with Console | Docker Compose, Console on port 9080 | [docker.md](docker.md), [console.md](console.md) |
| GitHub Actions | Setup action starts the runtime in your workflow | [github-actions.md](github-actions.md) |

## Limits worth knowing

- Simulith emulates **control-plane and data-plane behavior**, not the underlying infrastructure. For example, networking is metadata only (no packet routing) and EC2 instances are records with an optional SSH container, not virtual machines.
- Each service guide has a **What Simulith does not do** section; read it before depending on an edge case.
- Operation coverage and verify depth per service: [compatibility-matrix.md](compatibility-matrix.md).
