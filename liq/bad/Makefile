LIQ = $(wildcard *.liq)

all:

check:
	@for l in $(LIQ); do \
	  echo -n "Checking $$l..."; \
	  if liquidsoap --check $$l; then echo " passed, but should fail."; exit 1; fi; \
	  echo " failed as expected."; \
	done
