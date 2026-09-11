include zimbra.ver

.PHONY: release
release:
	@echo "Releasing zimbra v$(ZIMBRA_VER)"
	git push origin main
	@echo "Done"
