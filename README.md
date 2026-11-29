# lingua.nvim

[![Neovim](https://img.shields.io/badge/Neovim-0.12%2B-57A143?logo=neovim&logoColor=white)](https://neovim.io)
[![Lua](https://img.shields.io/badge/Lua-pure-2C2D72?logo=lua&logoColor=white)](./lua)
[![License](https://img.shields.io/badge/license-Apache%202.0-blue.svg)](./LICENSE)

Translate the paragraph under the cursor, the visual selection, or the word under the cursor. The result opens in a float next to the cursor. A word comes back as a card with the pronunciation, the part of speech, related forms and three examples.

The source language is detected by the model. Only the selected text is sent, plus the line before it and the line after it, so the model can tell which sense was meant. `curl` must be on `PATH`.

## Install

`vim.pack`:

```lua
vim.pack.add({ "https://github.com/a1401358759/lingua.nvim" })
```

[lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "a1401358759/lingua.nvim", event = "VeryLazy" }
```

## Commands

| Command | What it does |
|---|---|
| `:Lingua translate` | Translate the paragraph, or the selection in visual mode |
| `:Lingua word` | Show a card for the word under the cursor |
| `:Lingua config` | Pick the provider, model and effort |
| `:Lingua key set` | Enter the key for the current provider |
| `:Lingua! translate` | Translate again, ignoring the cache |
| `:checkhealth lingua` | Report whether curl and the key are present |

## Keys

| Mode | Key | Action |
|---|---|---|
| normal, visual | `<leader>tl` | Translate the paragraph or the selection |
| normal | `<leader>tw` | Word card |
| normal | `<leader>tc` | Config |
| normal | `<leader>tk` | Set the API key |
| normal | `<leader>tR` | Translate again, ignoring the cache |
| normal | `<leader>ty` | Copy the translation |
| float | `q`, `<Esc>` | Close |

Inside the config window, `j` and `k` move, `h` and `l` choose the provider or model pane, `<CR>` applies the row, `e` cycles the effort levels that provider supports, and `q` closes. A level the provider does not have is not offered. A key that is already mapped is left unchanged.

## Providers

OpenAI, Anthropic, Google Gemini, DeepSeek, xAI, OpenRouter, 阿里云百炼, Moonshot, 智谱 GLM and Ollama. OpenAI-compatible services share one request format. Anthropic and Gemini have their own.

The first time the config window opens, lingua asks that provider for its model list and uses the answer. The built-in names are only a fallback. Embedding and image models are left out.

`effort` is `off`, `low`, `medium`, `high` or `max`. Each provider maps those to its own parameter, and the config window only lists the ones it supports.

## Keys and config

A key is read from the environment variable first, then from `stdpath("data")/lingua/credentials.json` (mode 600), then from an `auth_cmd` on the provider. The key file is not the config file, so it can stay out of a dotfiles repository.

`:Lingua key set` opens a masked prompt. `<C-o>` reveals it. `<CR>` lists the provider's models first, and the key is stored only when that succeeds. Nothing is spent on a completion, and the key is never written to a log.

`stdpath("data")/lingua/config.json` keeps the provider, model, effort and target language, next to the key file and outside the Neovim config repository. The target defaults to `zh-CN`. The same file is rewritten when the config window applies a row.

```lua
require("lingua").setup({
  provider = "openai",
  model = "gpt-4o-mini",
  effort = "low",
  target = "zh-CN",
})
```

`setup` is optional. The defaults above already apply.

## Cache

A finished translation is stored under `stdpath("cache")/lingua`. The cache key is the text, the provider, the model, the effort and the target, so changing any of them translates again. `<leader>tR` skips the cache.

## Layout

```
lua/lingua/init.lua         setup and the commands
lua/lingua/translate.lua    run one translation
lua/lingua/source.lua       the paragraph, selection or word
lua/lingua/prompt.lua       what is sent, and how a word card is read back
lua/lingua/client.lua       the three request formats
lua/lingua/providers.lua    the ten services
lua/lingua/config.lua       config.json
lua/lingua/config_ui.lua    the config window
lua/lingua/credentials.lua  where the key comes from
lua/lingua/key.lua          the masked prompt
lua/lingua/cache.lua        saved translations
lua/lingua/view.lua         the float
plugin/lingua.lua           commands and keys
```
