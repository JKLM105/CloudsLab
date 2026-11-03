# Phase 1 — Performance Comparison Report

## Summary of Results
- **IaaS (Compute Engine VM):** Cold start = ~249.4ms, Warm median = ~212.1ms
- **PaaS (Cloud Run):** Cold start = ~649.1ms, Warm median = ~128.7ms
- **FaaS (Cloud Functions gen2):** Cold start = ~192.9ms, Warm median = ~130.0ms

## Observations & Trade-offs
1. **Cold Start Performance:** Cloud Run shows a noticeably higher cold-start time (~649ms) compared to Cloud Functions (~193ms) and the dedicated VM (~249ms), primarily due to container spin-up and routing setup overhead.
2. **Warm Latency:** Once warm, serverless offerings (Cloud Run and Cloud Functions) exhibit lower response latencies (~128-130ms) than the e2-micro VM (~212ms).
3. **Operational Cost & Maintenance:** The IaaS VM requires continuous running costs (external IPv4 charges) and OS maintenance, whereas PaaS and FaaS automatically scale to zero when idle, making them more cost-effective for variable workloads despite cold-start penalties.
