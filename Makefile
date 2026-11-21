GO := /usr/local/go/bin/go
SERVICES := registry ingestion sensor storage analytics

.PHONY: build test vet smoke clean

build:
	@mkdir -p bin
	@for s in $(SERVICES); do $(GO) build -o bin/$$s ./services/$$s; done

test:
	$(GO) test ./...

vet:
	$(GO) vet ./...

smoke:
	./scripts/smoke.sh

clean:
	rm -rf bin storage.db
