# company-ngram-ext

Fork of [company-ngram](https://github.com/kshramt/company-ngram) with support for multiple file extensions in the corpus directory.

## Why this fork?

Original `company-ngram` only reads `.txt` files from the corpus directory. This fork allows you to specify any file extensions (`.org`, `.md`, etc.) so you can use your org-mode notes, Markdown documents, or any text files as training corpus.

## Installation

### Dependencies

- Emacs 25+
- Python 3
- [company](https://company-mode.github.io/) package

### Setup

1. Clone this repository:

```bash
git clone https://github.com/Ypot/company-ngram-ext.git ~/path/to/company-ngram-ext
```

2. Add to your `init.el`:

```elisp
(add-to-list 'load-path "~/path/to/company-ngram-ext/")

(require 'company-ngram-ext)

(setq company-ngram-ext-data-dir "~/mi-corpus/")
(setq company-ngram-ext-extensions '(".org" ".txt" ".md"))
(setq company-ngram-ext-n 4)

(company-ngram-ext-init)
(add-to-list 'company-backends 'company-ngram-ext-backend)
```

3. Create your corpus directory and add files:

```bash
mkdir -p ~/mi-corpus
cp mis-notas.org ~/mi-corpus/
cp otro-documento.md ~/mi-corpus/
```

4. Restart Emacs or evaluate the config.

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `company-ngram-ext-data-dir` | `~/data/ngram` | Directory containing corpus files |
| `company-ngram-ext-extensions` | `(".txt")` | List of file extensions to include |
| `company-ngram-ext-n` | `5` | Maximum N of N-gram (uses N-1 previous words for prediction) |
| `company-ngram-ext-n-out-max` | `10000` | Maximum number of candidates |
| `company-ngram-ext-timeout` | `0.2` | Response timeout in seconds |

### Example: Using org-mode notes

```elisp
(setq company-ngram-ext-data-dir "~/org/corpus/")
(setq company-ngram-ext-extensions '(".org"))
(setq company-ngram-ext-n 5)
```

### Example: Multi-format corpus

```elisp
(setq company-ngram-ext-data-dir "~/notas/")
(setq company-ngram-ext-extensions '(".org" ".txt" ".md"))
(setq company-ngram-ext-n 4)
```

## Usage

Once configured, completion works automatically while typing. When you type text, company-ngram-ext will suggest words based on the n-grams learned from your corpus.

### Manual trigger

```elisp
;; Enable only in specific modes
(add-hook 'org-mode-hook #'turn-on-company-ngram-ext)
(add-hook 'text-mode-hook #'turn-on-company-ngram-ext)

;; Or globally
(global-company-mode t)
```

### Auto-refresh cache

To periodically save the corpus cache:

```elisp
(run-with-idle-timer 3600 t
                     (lambda ()
                       (company-ngram-ext-command "save_cache")))
```

## How it works

1. The Python script reads all files with specified extensions from `company-ngram-ext-data-dir`
2. It builds n-grams from the text (by default, 5-grams)
3. When you type, Emacs queries the Python process for suggestions
4. The fuzzy matching considers the previous N-1 words to predict the next word

## License

GPL-3.0 (same as original company-ngram)
