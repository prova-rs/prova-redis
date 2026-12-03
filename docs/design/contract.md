# Contract

This document states what `prova-redis` guarantees to the projects that depend on it. It is the
package's spec.

Each normative statement carries a `<!-- claim: id -->` anchor. A proof in `proofs/` names the claims
it proves with `covers`. `prova attest` fails on a claim that no passing proof covers, and `prova
specs backfill` fails on a proof that no claim backs.

## Provisioning

<!-- claim: provisions-a-resource -->
`require("redis").container(ctx, opts)` starts a Redis container and returns a table with three
fields: `client`, `url` and `container`.

<!-- claim: ready-when-returned -->
`container` returns a server that is ready: the first command a test sends is answered, with no
wait or retry in the test.

Two waits make that true. Prova waits for the port to open, and the package then sends `PING` until
the server answers `PONG`. An empty Redis answers as soon as its port opens, so the `PING` only
matters for a server that starts slowly, and no proof here can tell the two waits apart.

<!-- claim: host-url -->
`url` is `redis://127.0.0.1:PORT`, where `PORT` is the host port Docker mapped to the container's
port 6379. This is the address to hand an application under test that runs on the host.

<!-- claim: image-options -->
Without options, the package runs `redis:7-alpine`. `opts.tag` picks another tag of the `redis`
image. `opts.image` names a whole image reference, tag included, such as `redis:6-alpine`, and
replaces the default.

Don't pass `opts.image` and `opts.tag` together: when `opts.image` is set, prova ignores `opts.tag`
and pulls the image's `latest` tag.

Teardown is Prova's: the container is tied to `ctx`, and `prova.containerized` removes it when the
fixture's scope ends.

## The client

The client runs `redis-cli` inside the container, so it needs nothing installed on the host.

<!-- claim: set-get-round-trip -->
`client:set(key, value)` stores a value, and `client:get(key)` returns it.

<!-- claim: missing-is-nil -->
`client:get(key)` returns `nil` for a key that doesn't exist.

<!-- claim: exists -->
`client:exists(key)` returns `true` when the key exists and `false` when it doesn't.

<!-- claim: incr -->
`client:incr(key, by)` adds `by` to the key's integer value and returns the new value as a number.
Without `by`, it adds 1. A missing key starts from 0.

<!-- claim: del-counts -->
`client:del(key, ...)` deletes the keys it's given and returns how many of them existed.

<!-- claim: ping -->
`client:ping()` returns `PONG`.

<!-- claim: command-escape-hatch -->
`client:command(...)` runs any `redis-cli` command and returns its output with trailing whitespace
removed, or `nil` when the output is empty.
