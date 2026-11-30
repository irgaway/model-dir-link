# model-dir-link

Link model directories from a working tree into one stable cache path. The linker checks that each source exists, refuses to overwrite real directories, and reports stale symlinks before touching them.

```sh
bin/model-link --config config/models.json --check
```

Use `--dry-run` to preview links and `--force` to replace stale symlinks.

The default cache root is `~/.cache/model-link`.
