# Risks, uncertainties and validation boundaries

| Finding | Evidence / implication | Follow-up |
|---|---|---|
| Shared monolith and callbacks | Message/Conversation changes trigger multiple listeners and jobs | Review downstream flow/serialization diagrams with each change |
| Sparse explicit DB FKs | 12 declarations across 112 schema tables. ORM has many more relations | Check the physical data dictionary before relying on a database constraint |
| Tenant isolation in application | Account helper, policies, query scopes | Security-sensitive changes need targeted auth/scoping tests; static map is not a security audit |
| Async state and external delivery | Job queues and provider calls can fail or arrive out of order | Outgoing persistence is not delivery success; verify retries/idempotence per path |
| AI variability and external dependencies | Scope/reply checks and eval harness exist | Code checks are not guarantees of factuality or prompt-injection immunity; evaluate representative scenarios |
| Request log payload sensitivity | RequestRecorder stores input/step/output content | Verify configured retention/access before operational use; no customer payload copied into atlas |
| Legacy frontend and schema remnants | No tracked enterprise tree; old Captain/SLA/SAML-related assets remain | Presence is not product availability; retain historical classification until new source evidence |
| Deployment drift | The VYNOR kit declares supported topology and image distribution. Actual VPS configuration is UNKNOWN | Use the deployment runbook and separately verify actual environment when authorized |
| Mechanical inventory limits | Regex extracts declarations; Rails macros/metaprogramming and dynamic routes exist | Use source/runtime tooling before asserting full dispatch/call behavior |
| Documentation review receipt | Hash mismatch detects changed content, not whether prose is true | Reviewer must inspect meaning; a green check cannot replace human review |

UNKNOWN: active production feature flags, actual LLM/provider selection, queue depth, latency/throughput, security posture, backup restore performance, enabled plugins, live external delivery and business acceptance. No invented reproduction, SLA, production host, historical design rationale or successful UAT appears in this atlas.
