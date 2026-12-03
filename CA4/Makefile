# CA4 centralized deployment and validation automation
# Compatible with GNU Make 3.81

SHELL := /bin/bash
.DEFAULT_GOAL := help
.NOTPARALLEL:

.PHONY: help preflight plan deploy deploy-execute bootstrap cloud tunnel edge verify security audit report tunnel-stop status health stop stop-execute

help:
	@echo "===== CA4 AUTOMATION COMMANDS ====="
	@echo "make help           - Display available commands"
	@echo "make preflight      - Validate prerequisites"
	@echo "make plan           - Terraform infrastructure plan"
	@echo "make deploy         - Safe deployment dry-run"
	@echo "make deploy-execute - Execute application deployment"
	@echo "make bootstrap      - Install cloud Docker runtime"
	@echo "make cloud          - Deploy cloud services"
	@echo "make tunnel         - Establish SSH tunnel"
	@echo "make edge           - Deploy edge producer"
	@echo "make status         - Inspect current system status"
	@echo "make health         - Validate live system health"
	@echo "make verify         - Verify end-to-end pipeline"
	@echo "make security       - Run security validation"
	@echo "make audit          - Audit quantitative evidence"
	@echo "make report         - Regenerate resilience report"
	@echo "make tunnel-stop    - Stop SSH tunnel"
	@echo "make stop           - Safe shutdown dry-run"
	@echo "make stop-execute   - Execute application shutdown"
	@echo "==================================="

preflight:
	bash scripts/preflight.sh

plan:
	bash scripts/plan.sh

deploy:
	bash scripts/deploy-all.sh --dry-run

deploy-execute:
	bash scripts/deploy-all.sh --execute

bootstrap:
	bash scripts/bootstrap-cloud.sh

cloud:
	bash scripts/preflight.sh
	bash scripts/sync-cloud.sh
	bash scripts/configure-cloud-permissions.sh
	bash scripts/start-cloud-data.sh
	bash scripts/deploy-processor.sh

tunnel:
	bash scripts/start-tunnel.sh

edge:
	bash scripts/deploy-edge.sh

verify:
	bash scripts/verify-end-to-end.sh

security:
	bash scripts/verify-aws-security.sh
	bash scripts/verify-public-isolation.sh
	bash scripts/verify-tls-security.sh
	bash scripts/verify-mongodb-security.sh
	bash scripts/verify-docker-isolation.sh

audit:
	bash scripts/audit-resilience-evidence.sh

report:
	bash scripts/audit-resilience-evidence.sh
	python3 scripts/generate-resilience-report.py

tunnel-stop:
	bash scripts/stop-tunnel.sh

status:
	bash scripts/health.sh

health:
	bash scripts/health.sh
	bash scripts/verify-live-progress.sh

stop:
	bash scripts/stop-all.sh --dry-run

stop-execute:
	bash scripts/stop-all.sh --execute

