SCRIPT := ./merge-sync.sh
IMP_CONFIG := ./config/yamaha_imp.conf
PHASE_2_CONFIG := ./config/yamaha_phase_2.conf
PORTAL_CONFIG := ./config/yamaha_portal.conf
export REVERT_MR_URL := $(value MR_URL)


.PHONY: help pull-imp pull-imp-dry-run test pull-phase-2 pull-phase-2-dry-run pull-portal pull-portal-dry-run revert-mr revert-mr-dry-run

help:
	@printf '%s\n' 'Available commands:'
	@printf '%s\n' '  make pull-imp          Synchronize Yamaha IMP branches.'
	@printf '%s\n' '  make pull-imp-dry-run  Preview the Yamaha IMP synchronization.'
	@printf '%s\n' '  make revert-mr        Prompt for a develop MR URL and create revert MRs.'
	@printf '%s\n' '  make revert-mr-dry-run  Preview a revert using a develop MR URL.'
	@printf '%s\n' '  make test              Run offline workflow tests.'

pull-imp:
	@$(SCRIPT) --config $(IMP_CONFIG)

pull-imp-dry-run:
	@$(SCRIPT) --config $(IMP_CONFIG) --dry-run --verbose

pull-phase-2:
	@$(SCRIPT) --config $(PHASE_2_CONFIG)

pull-phase-2-dry-run:
	@$(SCRIPT) --config $(PHASE_2_CONFIG) --dry-run --verbose

pull-portal:
	@$(SCRIPT) --config $(PORTAL_CONFIG)

pull-portal-dry-run:
	@$(SCRIPT) --config $(PORTAL_CONFIG) --dry-run --verbose

revert-mr: REVERT_MODE := --apply
revert-mr-dry-run: REVERT_MODE := --dry-run

revert-mr revert-mr-dry-run:
	@url="$$REVERT_MR_URL"; \
	if [ -z "$$url" ]; then \
	  printf '%s' 'Merged develop MR URL: '; \
	  IFS= read -r url || exit 1; \
	fi; \
	./revert-mr.sh $(REVERT_MODE) --mr "$$url"

test:
	@bash ./tests/test-config.sh
	@./tests/test-merge-request.sh
	@bash ./tests/test-revert-mr.sh
