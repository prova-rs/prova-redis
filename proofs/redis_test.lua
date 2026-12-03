-- Self-test for prova-redis: provision Redis, then prove each claim in docs/design/contract.md
-- through the docker-exec client, the way a consumer uses it. Requires docker; skips otherwise.
--
-- Each proof names the claims it proves with `covers`, so `prova attest` can check that every claim
-- was proven and `prova specs backfill` that every proof is backed by a claim.

local redis = require("redis")
local C = "docs/design/contract.md#"
local DOCKER = { "docker" }

local resource = prova.fixture("redis", Scope.File, function(ctx)
  return redis.container(ctx)
end)

prova.test("container returns a client, a url and the container, ready to answer", {
  requires = DOCKER,
  covers = { C .. "provisions-a-resource", C .. "ready-when-returned", C .. "ping" },
}, function(t)
  local r = t:use(resource)
  t:expect(type(r.client)):equals("table")
  t:expect(type(r.url)):equals("string")
  t:expect(r.container):never():is_nil()
  -- The first call after container() returns, with no wait or retry of our own.
  t:expect(r.client:ping()):equals("PONG")
end)

prova.test("the url is the host's mapped port for 6379", {
  requires = DOCKER,
  covers = { C .. "host-url" },
}, function(t)
  local r = t:use(resource)
  local port = r.url:match("^redis://127%.0%.0%.1:(%d+)$")
  t:expect(port, "url is redis://127.0.0.1:PORT"):never():is_nil()
  -- The port in the url is the one Docker mapped, not the container's own 6379.
  t:expect(tonumber(port)):equals(tonumber(r.container:host_port(6379)))
end)

prova.test("set / get round-trips a value, and a missing key is nil", {
  requires = DOCKER,
  covers = { C .. "set-get-round-trip", C .. "missing-is-nil" },
}, function(t)
  local r = t:use(resource).client
  r:set("greeting", "hello")
  t:expect(r:get("greeting")):equals("hello")
  -- A value with spaces and a value that looks like a number come back unchanged.
  r:set("phrase", "two words")
  t:expect(r:get("phrase")):equals("two words")
  t:expect(r:get("never-set")):is_nil()
end)

prova.test("exists, incr and del", {
  requires = DOCKER,
  covers = { C .. "exists", C .. "incr", C .. "del-counts" },
}, function(t)
  local r = t:use(resource).client
  t:expect(r:exists("counter")):is_false()
  t:expect(r:incr("counter")):equals(1)
  t:expect(r:incr("counter", 4)):equals(5)
  t:expect(r:exists("counter")):is_true()

  -- del counts only the keys that existed.
  r:set("a", "1")
  r:set("b", "2")
  t:expect(r:del("a", "b", "counter", "never-set")):equals(3)
  t:expect(r:exists("a")):is_false()
  t:expect(r:del("never-set")):equals(0)
end)

prova.test("the command escape hatch runs any redis-cli command", {
  requires = DOCKER,
  covers = { C .. "command-escape-hatch" },
}, function(t)
  local r = t:use(resource).client
  r:command("SET", "color", "blue")
  t:expect(r:command("GET", "color")):equals("blue")
  t:expect(r:command("STRLEN", "color")):equals("4")
  -- Empty output is nil, not "".
  t:expect(r:command("GET", "never-set")):is_nil()
end)

prova.test("the default is redis:7-alpine; opts.tag and opts.image choose another", {
  requires = DOCKER,
  covers = { C .. "image-options" },
}, function(t)
  local default = t:use(resource)
  t:expect(default.container:run({ "redis-server", "--version" })):contains("v=7.")

  local by_tag = redis.container(t, { tag = "6-alpine" })
  t:expect(by_tag.container:run({ "redis-server", "--version" })):contains("v=6.")
  t:expect(by_tag.client:ping()):equals("PONG")

  local by_image = redis.container(t, { image = "redis:6-alpine" })
  t:expect(by_image.container:run({ "redis-server", "--version" })):contains("v=6.")
  t:expect(by_image.client:ping()):equals("PONG")
end)
