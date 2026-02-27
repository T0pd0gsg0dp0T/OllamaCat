# OllamaCat

A Bash script that generates an interactive HTML catalog of your locally installed Ollama models.

## Features

- **Alphabetically sorted** model listing
- **Collapsible dropdown sections** for each model
- **Comprehensive model information**:
  - Model name and size
  - `ollama list` output
  - `ollama show` details
  - `ollama show --modelfile` content
- **Interactive sorting** by various fields
- **Automatic backups** of existing catalogs
- **Clean HTML output** with proper escaping

## Usage

```bash
# Generate catalog (default: OllamaModelCatalog.html)
./OllamaModelCatalog.sh

# Generate catalog with custom filename
./OllamaModelCatalog.sh my-models.html
```

## Requirements

- Bash
- Ollama installed and running
- At least one Ollama model installed

## Output

The script generates a self-contained HTML file that can be:
- Opened in any web browser
- Shared with others
- Used for documentation
- Archived for model tracking

## How It Works

1. Backs up existing catalog file (if present) to `/tmp/`
2. Queries all installed Ollama models via `ollama list`
3. For each model:
   - Fetches basic info with `ollama show`
   - Fetches modelfile with `ollama show --modelfile`
4. Generates HTML with collapsible sections
5. Adds JavaScript for interactive sorting

## Example Output

The generated HTML includes:
- Model names in alphabetical order
- Click-to-expand sections for each model
- Sortable columns
- Responsive design for mobile/desktop viewing

## License

Personal use script. Use as-is.
