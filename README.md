# QAKF KIND Edition – v0.2.0 (prototype)
Adapted from the supplied QA repository commit 23db6061745c9b3b2cbe754d932b36bcd092df9d. Original LICENSE retained. Original six lab subjects, solutions and diagrams retained with environment adaptations. No cloud accounts required for core labs.

1. Read SETUP.md. Extract to C:\qakf-kind and open VS Code with PowerShell 7.
2. Complete Lab0.md. Keep the same cluster and namespaces between labs.
3. Run labs01 through labs06 in sequence. Appendices are optional; Appendix B dashboard is deferred.
4. For catch-up use `./starters/Restore-LabState.ps1 -Lab 4` (start of Lab 4). Add `-ReplaceNamespaces` only if you accept deleting all development and production resources. See ACCEPTANCE.md before classroom use.

Prototype is not runtime-tested. QA image contracts, ingress chart, optional images and Windows commands require desktop acceptance. Original sample IPs/output are illustrative, not expected exact values. Do not execute any lab against a non-training cluster. The original repository is not modified.
