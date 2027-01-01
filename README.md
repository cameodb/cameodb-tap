# CameoDB for Homebrew

The [Homebrew](https://brew.sh) formula for [CameoDB](https://cameodb.com), the engine built to
connect your data to AI. It needs a Mac with Apple Silicon.

## Install

```bash
brew install cameodb/tap/cameodb
brew services start cameodb
```

CameoDB now runs, and starts again at every login. Open
[localhost:9480/studio](http://localhost:9480/studio/) to browse and search it, or ask it how it is:

```bash
cameodb client health
```

It answers your Mac only, and asks for no key. To serve other machines, see
[Securing a Deployment](https://github.com/cameodb/cameodb/blob/main/docs/DEPLOYMENT.md#-securing-a-deployment)
first.

## Where things are

| | |
|---|---|
| Config | `/opt/homebrew/etc/cameodb/cameodb.toml` |
| Data | `/opt/homebrew/var/cameodb` |
| Logs | `/opt/homebrew/var/log/cameodb` |

After a change to the config: `brew services restart cameodb`.

## Upgrade

```bash
brew update
brew upgrade cameodb
brew services restart cameodb
```

Your config is kept. The new default is put beside it, as `cameodb.toml.default`.

## Uninstall

```bash
brew services stop cameodb
brew uninstall cameodb
```

The config, data and logs stay where they are, until you delete them.

## Problems and changes

Report problems at [cameodb/cameodb](https://github.com/cameodb/cameodb/issues). The formula is
written there too, by the release: a change made here is lost at the next one. Its template is
`crates/server/macos/cameodb.rb`.
