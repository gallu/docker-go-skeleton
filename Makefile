.PHONY: up up-mysql up-pg up-minimal down clean ps logs exec-go exec-mysql exec-pg build go-mod-init go-get go-mod-tidy go-mod-tidy-check go-mod-download go-vet go-fmt go-test all-clean disintegrate

override MODULE := $(value MODULE)
override PACKAGE := $(value PACKAGE)
export MODULE PACKAGE

define run_go
	@container=$$(docker compose ps --status running -q go) || exit $$?; \
	if [ -n "$$container" ]; then \
		docker compose exec -T --user "$$(id -u):$$(id -g)" \
			-e GOCACHE="/tmp/go-build-$$(id -u)" -e GOPATH="/tmp/gopath-$$(id -u)" \
			-e GOMODCACHE="/tmp/gopath-$$(id -u)/pkg/mod" go go $(1); \
	else \
		docker compose run --rm --no-deps --build --user "$$(id -u):$$(id -g)" \
			-e GOCACHE=/tmp/go-build -e GOPATH=/tmp/gopath \
			-e GOMODCACHE=/tmp/gopath/pkg/mod go go $(1); \
	fi
endef

up:
	docker compose --profile mysql --profile postgres up -d --build --remove-orphans

up-mysql:
	@containers=$$(docker compose --profile postgres ps -q postgres) || exit $$?; \
	if [ -n "$$containers" ]; then docker compose --profile postgres stop postgres; fi
	docker compose --profile mysql up -d --build

up-pg:
	@containers=$$(docker compose --profile mysql ps -q mysql) || exit $$?; \
	if [ -n "$$containers" ]; then docker compose --profile mysql stop mysql; fi
	docker compose --profile postgres up -d --build

up-minimal:
	@containers=$$(docker compose --profile mysql --profile postgres ps -q mysql postgres redis) || exit $$?; \
	if [ -n "$$containers" ]; then docker compose --profile mysql --profile postgres stop mysql postgres redis; fi
	docker compose up -d --build nginx go

down:
	docker compose --profile mysql --profile postgres down

clean:
	docker compose --profile mysql --profile postgres down --rmi local --volumes

ps:
	docker compose --profile mysql --profile postgres ps

logs:
	docker compose --profile mysql --profile postgres logs -f

exec-go:
	docker compose exec go bash

exec-mysql:
	docker compose exec mysql bash

exec-pg:
	docker compose exec postgres bash

build:
	sh scripts/setup.sh
	docker compose run --rm --no-deps --build --user "$$(id -u):$$(id -g)" \
		-e GOCACHE=/tmp/go-build -e GOPATH=/tmp/gopath -e GOMODCACHE=/tmp/gopath/pkg/mod go build.sh

go-mod-init:
	@if [ -z "$${MODULE:-}" ]; then echo 'Usage: make go-mod-init MODULE=example.com/myapp' >&2; exit 2; fi; \
	case "$$MODULE" in -*) echo 'MODULE must be a module path, not a Go flag.' >&2; exit 2;; esac
	$(call run_go,mod init "$$MODULE")

go-get:
	@if [ -z "$${PACKAGE:-}" ]; then echo 'Usage: make go-get PACKAGE=example.com/module@v1.0.0' >&2; exit 2; fi; \
	case "$$PACKAGE" in -*) echo 'PACKAGE must be a package or module path, not a Go flag.' >&2; exit 2;; esac
	$(call run_go,get "$$PACKAGE")

go-mod-tidy:
	$(call run_go,mod tidy)

go-mod-tidy-check:
	$(call run_go,mod tidy -diff)

go-mod-download:
	$(call run_go,mod download)

go-vet:
	$(call run_go,vet ./...)

go-fmt:
	$(call run_go,fmt ./...)

go-test:
	$(call run_go,test ./...)

all-clean:
	docker system prune -f

disintegrate:
	docker system prune -a --volumes -f
