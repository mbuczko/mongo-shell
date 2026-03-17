# mongo-shell.el

An Emacs package that runs a [mongosh](https://www.mongodb.com/docs/mongodb-shell/) process inside Emacs and lets you interact with MongoDB from your editor.

## Features

- Start a `mongosh` process as a comint buffer with `M-x mongo-shell-start`
- Connect to named MongoDB instances stored in `authinfo` file with `M-x mongo-shell-connect`
- Send arbitrary queries to the running shell with `mongo-shell-send`
- Evaluate queries synchronously and capture their output via `mongo-shell-eval-sync`
- **Org Babel integration** - execute `#+begin_src mongosh :results output :wrap src mongo-shell` source blocks in Org mode and see results inline

## Requirements

- Emacs 24.3+
- `mongosh` installed and on your `PATH`

## Installation

Clone the repository and add it to your load path:

```elisp
(add-to-list 'load-path "/path/to/mongo-shell")
(require 'mongo-shell)
```

Add `mongosh` to languages handled by org-babel:

``` elisp
(after! org
  (add-to-list 'org-src-lang-modes '("mongosh" . mongo-shell)))
```

Optionally, add a shortcut to quickly create mongo-shell org-blocks:

``` elisp
(after! org-tempo
  ;; this allows to use <m <TAB> expansion
  (add-to-list 'org-structure-template-alist '("m" . "src mongosh :results output :wrap src mongo-shell")))
```

## Configuration

| Variable | Default | Description |
|---|---|---|
| `mongo-shell-default-url` | `"mongodb://localhost:27017"` | Default connection string used when starting a shell without specifying one |
| `mongo-shell-default-timeout` | `30` | Timeout in seconds for synchronous query evaluation via `mongo-shell-eval-sync` |

Example:

```elisp
(setq mongo-shell-default-url "mongodb://localhost:27017/mydb")
(setq mongo-shell-default-timeout 60)
```

## Usage

### Start a shell

```
M-x mongo-shell-start
```

Prompts for a connection string. Defaults to `mongodb://localhost:27017/?directConnection=true`.

### Connect from authinfo

Store credentials in `~/.authinfo.gpg`. The `port mongodb` field is the discriminator — only entries with `port mongodb` are shown by `mongo-shell-connect`:

```
machine mongo/prod    password mongodb://user:pass@prod-host/db    port mongodb
machine mongo/staging password mongodb://user:pass@staging-host/db port mongodb
machine mongo/local   password mongodb://localhost:27017/db        port mongodb
```

Then run:

```
M-x mongo-shell-connect
```

A completion prompt lists all entries with `port mongodb`. Entries without this field are ignored.

### Org Babel

Evaluate MongoDB queries directly in Org mode source blocks:

```org
#+begin_src mongosh :results output :wrap src mongo-shell
db.users.find({ active: true }).limit(5)
#+end_src
```

Press `C-c C-c` on the block to execute it and insert the results.
