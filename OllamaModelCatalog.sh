#!/bin/bash
#===============================================================================
# OllamaModelCatalog.sh - Generate an interactive HTML catalog of Ollama models
#
# Creates an alphabetically sorted HTML document with collapsible dropdown
# sections containing info from: ollama list, ollama show, ollama show --modelfile
# Includes sorting options by various fields.
#===============================================================================

# Configuration
OUTPUT_FILE="${1:-OllamaModelCatalog.html}"
BACKUP_DIR="/tmp"
TIMESTAMP=$(date '+%Y-%m-%d_%H-%M-%S')

# Colors for terminal output (progress only)
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

#-------------------------------------------------------------------------------
# Helper Functions
#-------------------------------------------------------------------------------

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

print_success() {
    echo -e "${GREEN}[DONE]${NC} $1" >&2
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

backup_if_exists() {
    if [[ -f "$OUTPUT_FILE" ]]; then
        local backup_file="${BACKUP_DIR}/$(basename "$OUTPUT_FILE").backup_${TIMESTAMP}"
        cp "$OUTPUT_FILE" "$backup_file"
        print_status "Backed up existing file to: $backup_file"
    fi
}

# Escape HTML special characters
html_escape() {
    local text="${1:-}"
    if [[ -z "$text" ]]; then
        echo ""
    else
        echo "$text" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g'
    fi
}

# Get license type from license text
get_license_type() {
    local license_text="${1:-}"
    [[ -z "$license_text" ]] && { echo "Unknown"; return; }
    if echo "$license_text" | grep -qi "apache"; then
        echo "Apache License 2.0"
    elif echo "$license_text" | grep -qi "mit license"; then
        echo "MIT License"
    elif echo "$license_text" | grep -qi "gemma"; then
        echo "Gemma Terms of Use"
    elif echo "$license_text" | grep -qi "llama"; then
        echo "Llama License"
    elif echo "$license_text" | grep -qi "creative commons"; then
        echo "Creative Commons"
    elif echo "$license_text" | grep -qi "gpl"; then
        echo "GPL License"
    else
        echo "$license_text" | grep -v '^$' | head -n 1 | cut -c1-50
    fi
}

# Convert size string to bytes for sorting (e.g., "5.2 GB" -> 5200000000)
size_to_bytes() {
    local size_str="${1:-0}"
    local num=$(echo "$size_str" | awk '{print $1}')
    local unit=$(echo "$size_str" | awk '{print $2}' | tr '[:lower:]' '[:upper:]')

    case "$unit" in
        KB) echo "$num * 1024" | bc 2>/dev/null || echo "0" ;;
        MB) echo "$num * 1024 * 1024" | bc 2>/dev/null || echo "0" ;;
        GB) echo "$num * 1024 * 1024 * 1024" | bc 2>/dev/null || echo "0" ;;
        TB) echo "$num * 1024 * 1024 * 1024 * 1024" | bc 2>/dev/null || echo "0" ;;
        *) echo "0" ;;
    esac
}

# Convert relative time to sortable days ago value
modified_to_days() {
    local mod_str="${1:-}"
    local num=$(echo "$mod_str" | awk '{print $1}')
    local unit=$(echo "$mod_str" | awk '{print $2}')

    case "$unit" in
        minute*|min*) echo "0" ;;
        hour*) echo "0" ;;
        day*) echo "${num:-0}" ;;
        week*) echo "$((${num:-0} * 7))" ;;
        month*) echo "$((${num:-0} * 30))" ;;
        year*) echo "$((${num:-0} * 365))" ;;
        *) echo "9999" ;;
    esac
}

# Convert parameter string to number (e.g., "8.2B" -> 8200000000)
params_to_num() {
    local param_str="${1:-0}"
    local num=$(echo "$param_str" | sed 's/[^0-9.]//g')
    local suffix=$(echo "$param_str" | sed 's/[0-9.]//g' | tr '[:lower:]' '[:upper:]')

    [[ -z "$num" ]] && num="0"

    case "$suffix" in
        K) echo "$num * 1000" | bc 2>/dev/null || echo "0" ;;
        M) echo "$num * 1000000" | bc 2>/dev/null || echo "0" ;;
        B) echo "$num * 1000000000" | bc 2>/dev/null || echo "0" ;;
        *) echo "${num:-0}" ;;
    esac
}

#-------------------------------------------------------------------------------
# Main Script
#-------------------------------------------------------------------------------

main() {
    print_status "Starting Ollama Model Catalog generation..."

    if ! command -v ollama &> /dev/null; then
        print_error "ollama command not found. Please install Ollama first."
        exit 1
    fi

    print_status "Fetching model list..."
    local raw_list
    raw_list=$(ollama list 2>/dev/null)

    if [[ -z "$raw_list" ]]; then
        print_error "No models found or ollama list failed."
        exit 1
    fi

    local models
    models=$(echo "$raw_list" | awk 'NR > 1 {print $1}' | sort -f)

    local model_count
    model_count=$(echo "$models" | wc -l)

    if [[ $model_count -eq 0 ]]; then
        print_error "No models found."
        exit 1
    fi

    print_status "Found $model_count models. Processing..."
    backup_if_exists

    # Start HTML output
    {
        cat << 'HTMLHEAD'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Ollama Model Catalog</title>
    <style>
        :root {
            --bg-primary: #1a1a2e;
            --bg-secondary: #16213e;
            --bg-tertiary: #0f3460;
            --text-primary: #eaeaea;
            --text-secondary: #a0a0a0;
            --accent: #e94560;
            --accent-hover: #ff6b6b;
            --border: #2a2a4a;
            --success: #4ade80;
            --info: #60a5fa;
        }
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: var(--bg-primary);
            color: var(--text-primary);
            line-height: 1.6;
            padding: 20px;
        }
        .container { max-width: 1200px; margin: 0 auto; }
        header {
            text-align: center;
            padding: 30px;
            background: linear-gradient(135deg, var(--bg-secondary), var(--bg-tertiary));
            border-radius: 12px;
            margin-bottom: 30px;
            border: 1px solid var(--border);
        }
        h1 { color: var(--accent); font-size: 2.5em; margin-bottom: 10px; }
        .meta { color: var(--text-secondary); }
        .controls {
            display: flex;
            gap: 10px;
            justify-content: center;
            margin: 20px 0;
            flex-wrap: wrap;
            align-items: center;
        }
        .control-group {
            display: flex;
            gap: 8px;
            align-items: center;
            flex-wrap: wrap;
            justify-content: center;
        }
        .control-label {
            color: var(--text-secondary);
            font-size: 14px;
            font-weight: 500;
        }
        button {
            background: var(--accent);
            color: white;
            border: none;
            padding: 10px 20px;
            border-radius: 6px;
            cursor: pointer;
            font-size: 14px;
            transition: all 0.3s;
        }
        button:hover { background: var(--accent-hover); }
        button.active {
            background: var(--success);
            box-shadow: 0 0 10px rgba(74, 222, 128, 0.4);
        }
        button.sort-btn {
            background: var(--bg-tertiary);
            border: 1px solid var(--border);
            padding: 8px 14px;
            font-size: 13px;
        }
        button.sort-btn:hover {
            background: var(--bg-secondary);
            border-color: var(--accent);
        }
        button.sort-btn.active {
            background: var(--accent);
            border-color: var(--accent);
        }
        .sort-direction {
            background: var(--bg-tertiary);
            border: 1px solid var(--border);
            padding: 8px 12px;
            border-radius: 6px;
            cursor: pointer;
            font-size: 16px;
            transition: all 0.3s;
        }
        .sort-direction:hover { border-color: var(--accent); }
        select {
            background: var(--bg-secondary);
            color: var(--text-primary);
            border: 1px solid var(--border);
            padding: 10px 15px;
            border-radius: 6px;
            font-size: 14px;
            cursor: pointer;
        }
        select:hover { border-color: var(--accent); }
        .search-box {
            padding: 10px 15px;
            border-radius: 6px;
            border: 1px solid var(--border);
            background: var(--bg-secondary);
            color: var(--text-primary);
            font-size: 14px;
            width: 250px;
        }
        .search-box:focus {
            outline: none;
            border-color: var(--accent);
        }
        .sort-info {
            width: 100%;
            text-align: center;
            color: var(--text-secondary);
            font-size: 13px;
            margin-top: 10px;
        }
        .summary-table {
            width: 100%;
            border-collapse: collapse;
            margin: 20px 0;
            background: var(--bg-secondary);
            border-radius: 8px;
            overflow: hidden;
        }
        .summary-table th, .summary-table td {
            padding: 12px 15px;
            text-align: left;
            border-bottom: 1px solid var(--border);
        }
        .summary-table th {
            background: var(--bg-tertiary);
            color: var(--accent);
            font-weight: 600;
            cursor: pointer;
            user-select: none;
            transition: background 0.3s;
        }
        .summary-table th:hover { background: #1a4a7a; }
        .summary-table th.sorted { color: var(--success); }
        .summary-table th .sort-arrow { margin-left: 5px; font-size: 12px; }
        .summary-table tr:hover { background: var(--bg-tertiary); }
        .model-card {
            background: var(--bg-secondary);
            border: 1px solid var(--border);
            border-radius: 8px;
            margin: 15px 0;
            overflow: hidden;
        }
        .model-card summary {
            padding: 15px 20px;
            cursor: pointer;
            display: flex;
            justify-content: space-between;
            align-items: center;
            background: var(--bg-tertiary);
            font-weight: 600;
            font-size: 1.1em;
        }
        .model-card summary:hover { background: #1a4a7a; }
        .model-card summary::marker { color: var(--accent); }
        .model-card[open] summary { border-bottom: 1px solid var(--border); }
        .model-content { padding: 20px; }
        .model-badges {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
        }
        .badge {
            background: var(--bg-primary);
            padding: 4px 10px;
            border-radius: 12px;
            font-size: 0.8em;
            color: var(--text-secondary);
        }
        .badge.size { border: 1px solid var(--success); color: var(--success); }
        .badge.quant { border: 1px solid var(--accent); color: var(--accent); }
        .badge.arch { border: 1px solid var(--info); color: var(--info); }
        .subsection {
            margin: 10px 0;
            border: 1px solid var(--border);
            border-radius: 6px;
        }
        .subsection summary {
            padding: 10px 15px;
            cursor: pointer;
            background: var(--bg-primary);
            font-weight: 500;
            color: var(--accent);
        }
        .subsection summary:hover { background: #252545; }
        .subsection-content {
            padding: 15px;
            background: var(--bg-primary);
            border-top: 1px solid var(--border);
        }
        .info-grid {
            display: grid;
            grid-template-columns: 150px 1fr;
            gap: 8px;
        }
        .info-label { color: var(--text-secondary); font-weight: 500; }
        .info-value { color: var(--text-primary); }
        pre {
            background: #0d0d1a;
            padding: 15px;
            border-radius: 6px;
            overflow-x: auto;
            font-size: 0.9em;
            white-space: pre-wrap;
            word-wrap: break-word;
        }
        .capability-list {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
        }
        .capability {
            background: var(--bg-tertiary);
            padding: 5px 12px;
            border-radius: 4px;
            font-size: 0.9em;
        }
        footer {
            text-align: center;
            padding: 30px;
            color: var(--text-secondary);
            margin-top: 30px;
        }
        .hidden { display: none; }
        #modelContainer { transition: opacity 0.2s; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>Ollama Model Catalog</h1>
HTMLHEAD

        echo "            <p class=\"meta\">Generated: $(date '+%Y-%m-%d %H:%M:%S') | Total Models: $model_count</p>"

        cat << 'HTMLCONTROLS'
        </header>

        <div class="controls">
            <div class="control-group">
                <input type="text" class="search-box" id="searchBox" placeholder="Search models..." onkeyup="filterModels()">
            </div>
            <div class="control-group">
                <span class="control-label">Architecture:</span>
                <select id="archFilter" onchange="filterModels()">
                    <option value="">All Architectures</option>
                </select>
            </div>
            <div class="control-group">
                <span class="control-label">Quantization:</span>
                <select id="quantFilter" onchange="filterModels()">
                    <option value="">All Quantizations</option>
                </select>
            </div>
            <div class="control-group">
                <button onclick="clearFilters()">Clear Filters</button>
                <button onclick="expandAll()">Expand All</button>
                <button onclick="collapseAll()">Collapse All</button>
            </div>
        </div>

        <div class="controls">
            <span class="control-label">Sort by:</span>
            <div class="control-group">
                <button class="sort-btn active" onclick="sortModels('name', this)" data-field="name">Name</button>
                <button class="sort-btn" onclick="sortModels('size', this)" data-field="size">Size</button>
                <button class="sort-btn" onclick="sortModels('params', this)" data-field="params">Parameters</button>
                <button class="sort-btn" onclick="sortModels('context', this)" data-field="context">Context</button>
                <button class="sort-btn" onclick="sortModels('embedding', this)" data-field="embedding">Embedding</button>
                <button class="sort-btn" onclick="sortModels('arch', this)" data-field="arch">Architecture</button>
                <button class="sort-btn" onclick="sortModels('quant', this)" data-field="quant">Quantization</button>
                <button class="sort-btn" onclick="sortModels('modified', this)" data-field="modified">Modified</button>
            </div>
            <button class="sort-direction" onclick="toggleSortDirection()" id="sortDirBtn" title="Toggle sort direction">↑</button>
        </div>
        <div class="sort-info" id="sortInfo">Sorted by: Name (A-Z)</div>
        <div class="sort-info" id="filterInfo">Showing all models</div>

        <details class="model-card" id="summaryTable">
            <summary>Quick Reference Summary Table</summary>
            <div class="model-content">
                <table class="summary-table" id="summaryTableContent">
                    <thead>
                        <tr>
                            <th onclick="sortTable(0, 'string')" data-col="0">Model Name <span class="sort-arrow">↕</span></th>
                            <th onclick="sortTable(1, 'size')" data-col="1">Size <span class="sort-arrow">↕</span></th>
                            <th onclick="sortTable(2, 'string')" data-col="2">Quantization <span class="sort-arrow">↕</span></th>
                            <th onclick="sortTable(3, 'params')" data-col="3">Parameters <span class="sort-arrow">↕</span></th>
                            <th onclick="sortTable(4, 'string')" data-col="4">Architecture <span class="sort-arrow">↕</span></th>
                            <th onclick="sortTable(5, 'number')" data-col="5">Context <span class="sort-arrow">↕</span></th>
                            <th onclick="sortTable(6, 'number')" data-col="6">Embedding <span class="sort-arrow">↕</span></th>
                        </tr>
                    </thead>
                    <tbody id="summaryTableBody">
HTMLCONTROLS

        # Generate summary table rows
        while IFS= read -r model; do
            local list_info size show_info quant params arch ctx_len embed_len
            list_info=$(echo "$raw_list" | grep "^${model}[[:space:]]" | head -1)
            size=$(echo "$list_info" | awk '{print $3" "$4}')
            show_info=$(ollama show "$model" 2>/dev/null || echo "")
            quant=$(echo "$show_info" | grep -E "^\s*quantization" | awk '{print $2}' | head -1)
            params=$(echo "$show_info" | grep -E "^\s*parameters" | awk '{print $2}' | head -1)
            arch=$(echo "$show_info" | grep -E "^\s*architecture" | awk '{print $2}' | head -1)
            ctx_len=$(echo "$show_info" | grep -E "^\s*context length" | awk '{print $3}' | head -1)
            embed_len=$(echo "$show_info" | grep -E "^\s*embedding length" | awk '{print $3}' | head -1)

            echo "                        <tr>"
            echo "                            <td>$(html_escape "$model")</td>"
            echo "                            <td>${size:-N/A}</td>"
            echo "                            <td>${quant:-N/A}</td>"
            echo "                            <td>${params:-N/A}</td>"
            echo "                            <td>${arch:-N/A}</td>"
            echo "                            <td>${ctx_len:-N/A}</td>"
            echo "                            <td>${embed_len:-N/A}</td>"
            echo "                        </tr>"
        done <<< "$models"

        cat << 'HTMLTABLEEND'
                    </tbody>
                </table>
            </div>
        </details>

        <h2 style="margin: 30px 0 15px; color: var(--accent);">Detailed Model Information</h2>
        <div id="modelContainer">
HTMLTABLEEND

        # Generate detailed model cards
        local current=0
        while IFS= read -r model; do
            ((current++))
            print_status "Processing ($current/$model_count): $model" >&2

            local list_info model_id size modified show_output modelfile
            list_info=$(echo "$raw_list" | grep "^${model}[[:space:]]" | head -1)
            model_id=$(echo "$list_info" | awk '{print $2}')
            size=$(echo "$list_info" | awk '{print $3" "$4}')
            modified=$(echo "$list_info" | awk '{$1=$2=$3=$4=""; print $0}' | sed 's/^[[:space:]]*//')

            show_output=$(ollama show "$model" 2>/dev/null || echo "Error fetching model info")
            modelfile=$(ollama show "$model" --modelfile 2>/dev/null || echo "Error fetching modelfile")

            local arch params ctx_len embed_len quant
            arch=$(echo "$show_output" | grep -E "^\s*architecture" | awk '{print $2}')
            params=$(echo "$show_output" | grep -E "^\s*parameters" | awk '{print $2}')
            ctx_len=$(echo "$show_output" | grep -E "^\s*context length" | awk '{print $3}')
            embed_len=$(echo "$show_output" | grep -E "^\s*embedding length" | awk '{print $3}')
            quant=$(echo "$show_output" | grep -E "^\s*quantization" | awk '{print $2}')

            # Calculate sortable values
            local size_bytes modified_days params_num
            size_bytes=$(size_to_bytes "$size")
            modified_days=$(modified_to_days "$modified")
            params_num=$(params_to_num "$params")

            local capabilities
            capabilities=$(echo "$show_output" | sed -n '/Capabilities/,/^[[:space:]]*$/p' | \
                          grep -v "Capabilities" | grep -v "^$" | awk '{print $1}')

            local system_prompt
            system_prompt=$(echo "$show_output" | sed -n '/^[[:space:]]*System$/,/^[[:space:]]*License$/p' | \
                           grep -v "^[[:space:]]*System$" | grep -v "^[[:space:]]*License$" | \
                           grep -v "^[[:space:]]*\.\.\.[[:space:]]*$")

            local license_section license_type
            license_section=$(echo "$show_output" | sed -n '/^[[:space:]]*License$/,/^$/p' | \
                             grep -v "^[[:space:]]*License$")
            license_type=$(get_license_type "$license_section")

            local param_section
            param_section=$(echo "$show_output" | sed -n '/^[[:space:]]*Parameters$/,/^[[:space:]]*[A-Z]/p' | \
                           grep -v "^[[:space:]]*Parameters$" | grep -v "^[[:space:]]*[A-Z]" | grep -v "^$")

            # Strip license from modelfile for display
            local modelfile_stripped
            modelfile_stripped=$(echo "$modelfile" | awk '
                /^LICENSE """/ { in_license=1; print "LICENSE \"\"\"[License text omitted for brevity]\"\"\""; next }
                /^LICENSE / && !/^LICENSE """/ { print "LICENSE [omitted]"; next }
                in_license && /^"""$/ { in_license=0; next }
                in_license { next }
                { print }
            ')

            # Output model card with data attributes for sorting
            echo "        <details class=\"model-card\" data-name=\"$(html_escape "$model")\" data-size=\"${size_bytes:-0}\" data-modified=\"${modified_days:-9999}\" data-context=\"${ctx_len:-0}\" data-embedding=\"${embed_len:-0}\" data-arch=\"${arch:-zzz}\" data-quant=\"${quant:-zzz}\" data-params=\"${params_num:-0}\">"
            echo "            <summary>"
            echo "                <span>$(html_escape "$model")</span>"
            echo "                <div class=\"model-badges\">"
            echo "                    <span class=\"badge size\">${size:-N/A}</span>"
            echo "                    <span class=\"badge quant\">${quant:-N/A}</span>"
            echo "                    <span class=\"badge arch\">${arch:-N/A}</span>"
            echo "                </div>"
            echo "            </summary>"
            echo "            <div class=\"model-content\">"

            # Overview subsection
            echo "                <details class=\"subsection\" open>"
            echo "                    <summary>Overview</summary>"
            echo "                    <div class=\"subsection-content\">"
            echo "                        <div class=\"info-grid\">"
            echo "                            <span class=\"info-label\">Name:</span><span class=\"info-value\">$(html_escape "$model")</span>"
            echo "                            <span class=\"info-label\">ID:</span><span class=\"info-value\">${model_id:-N/A}</span>"
            echo "                            <span class=\"info-label\">Size:</span><span class=\"info-value\">${size:-N/A}</span>"
            echo "                            <span class=\"info-label\">Modified:</span><span class=\"info-value\">${modified:-N/A}</span>"
            echo "                        </div>"
            echo "                    </div>"
            echo "                </details>"

            # Specifications subsection
            echo "                <details class=\"subsection\">"
            echo "                    <summary>Model Specifications</summary>"
            echo "                    <div class=\"subsection-content\">"
            echo "                        <div class=\"info-grid\">"
            echo "                            <span class=\"info-label\">Architecture:</span><span class=\"info-value\">${arch:-N/A}</span>"
            echo "                            <span class=\"info-label\">Parameters:</span><span class=\"info-value\">${params:-N/A}</span>"
            echo "                            <span class=\"info-label\">Context Length:</span><span class=\"info-value\">${ctx_len:-N/A}</span>"
            echo "                            <span class=\"info-label\">Embedding Length:</span><span class=\"info-value\">${embed_len:-N/A}</span>"
            echo "                            <span class=\"info-label\">Quantization:</span><span class=\"info-value\">${quant:-N/A}</span>"
            echo "                        </div>"
            echo "                    </div>"
            echo "                </details>"

            # Capabilities subsection
            echo "                <details class=\"subsection\">"
            echo "                    <summary>Capabilities</summary>"
            echo "                    <div class=\"subsection-content\">"
            echo "                        <div class=\"capability-list\">"
            if [[ -n "$capabilities" ]]; then
                while IFS= read -r cap; do
                    [[ -n "$cap" ]] && echo "                            <span class=\"capability\">$cap</span>"
                done <<< "$capabilities"
            else
                echo "                            <span class=\"capability\">completion</span>"
            fi
            echo "                        </div>"
            echo "                    </div>"
            echo "                </details>"

            # Parameters subsection
            echo "                <details class=\"subsection\">"
            echo "                    <summary>Parameters</summary>"
            echo "                    <div class=\"subsection-content\">"
            if [[ -n "$param_section" ]]; then
                echo "                        <pre>$(html_escape "$param_section")</pre>"
            else
                echo "                        <p>Default parameters</p>"
            fi
            echo "                    </div>"
            echo "                </details>"

            # System Prompt subsection (FULL - no truncation)
            echo "                <details class=\"subsection\">"
            echo "                    <summary>System Prompt</summary>"
            echo "                    <div class=\"subsection-content\">"
            if [[ -n "$system_prompt" ]]; then
                echo "                        <pre>$(html_escape "$system_prompt")</pre>"
            else
                echo "                        <p>No system prompt defined</p>"
            fi
            echo "                    </div>"
            echo "                </details>"

            # License subsection (TRUNCATED - summary only)
            echo "                <details class=\"subsection\">"
            echo "                    <summary>License</summary>"
            echo "                    <div class=\"subsection-content\">"
            echo "                        <p><strong>Type:</strong> ${license_type:-Unknown}</p>"
            echo "                        <p><em>(Full license text omitted for brevity)</em></p>"
            echo "                    </div>"
            echo "                </details>"

            # Modelfile subsection (FULL except license)
            echo "                <details class=\"subsection\">"
            echo "                    <summary>Modelfile</summary>"
            echo "                    <div class=\"subsection-content\">"
            echo "                        <pre>$(html_escape "$modelfile_stripped")</pre>"
            echo "                    </div>"
            echo "                </details>"

            echo "            </div>"
            echo "        </details>"

        done <<< "$models"

        # Footer and scripts
        cat << 'HTMLFOOTER'
        </div>

        <footer>
            <p>Ollama Model Catalog - Auto-generated documentation</p>
        </footer>
    </div>

    <script>
        // Current sort state
        let currentSort = 'name';
        let sortAscending = true;

        // Sort field display names
        const sortNames = {
            name: 'Name',
            size: 'Size',
            params: 'Parameters',
            context: 'Context Length',
            embedding: 'Embedding Length',
            arch: 'Architecture',
            quant: 'Quantization',
            modified: 'Modified Date'
        };

        function expandAll() {
            document.querySelectorAll('details.model-card[data-name]').forEach(d => d.open = true);
        }

        function collapseAll() {
            document.querySelectorAll('details.model-card[data-name]').forEach(d => d.open = false);
        }

        function clearFilters() {
            document.getElementById('searchBox').value = '';
            document.getElementById('archFilter').value = '';
            document.getElementById('quantFilter').value = '';
            filterModels();
        }

        function filterModels() {
            const query = document.getElementById('searchBox').value.toLowerCase();
            const archFilter = document.getElementById('archFilter').value.toLowerCase();
            const quantFilter = document.getElementById('quantFilter').value.toLowerCase();

            document.querySelectorAll('details.model-card[data-name]').forEach(card => {
                const name = card.dataset.name.toLowerCase();
                const arch = (card.dataset.arch || '').toLowerCase();
                const quant = (card.dataset.quant || '').toLowerCase();

                const matchesSearch = name.includes(query);
                const matchesArch = !archFilter || arch === archFilter;
                const matchesQuant = !quantFilter || quant === quantFilter;

                card.classList.toggle('hidden', !(matchesSearch && matchesArch && matchesQuant));
            });

            // Update visible count
            const visible = document.querySelectorAll('details.model-card[data-name]:not(.hidden)').length;
            const total = document.querySelectorAll('details.model-card[data-name]').length;
            document.getElementById('filterInfo').textContent = `Showing ${visible} of ${total} models`;
        }

        function toggleSortDirection() {
            sortAscending = !sortAscending;
            document.getElementById('sortDirBtn').textContent = sortAscending ? '↑' : '↓';
            sortModels(currentSort);
        }

        function updateSortInfo() {
            const direction = sortAscending ?
                (currentSort === 'name' || currentSort === 'arch' || currentSort === 'quant' ? 'A-Z' : 'Low-High') :
                (currentSort === 'name' || currentSort === 'arch' || currentSort === 'quant' ? 'Z-A' : 'High-Low');

            // Special case for modified - reverse the label logic
            let displayDir = direction;
            if (currentSort === 'modified') {
                displayDir = sortAscending ? 'Newest First' : 'Oldest First';
            }

            document.getElementById('sortInfo').textContent = `Sorted by: ${sortNames[currentSort]} (${displayDir})`;
        }

        function sortModels(field, btn) {
            // Update active button
            if (btn) {
                document.querySelectorAll('.sort-btn').forEach(b => b.classList.remove('active'));
                btn.classList.add('active');
            }

            currentSort = field;
            const container = document.getElementById('modelContainer');
            const cards = Array.from(container.querySelectorAll('details.model-card[data-name]'));

            cards.sort((a, b) => {
                let aVal, bVal;

                if (field === 'name' || field === 'arch' || field === 'quant') {
                    aVal = (a.dataset[field] || '').toLowerCase();
                    bVal = (b.dataset[field] || '').toLowerCase();
                    return sortAscending ? aVal.localeCompare(bVal) : bVal.localeCompare(aVal);
                } else {
                    aVal = parseFloat(a.dataset[field]) || 0;
                    bVal = parseFloat(b.dataset[field]) || 0;
                    return sortAscending ? aVal - bVal : bVal - aVal;
                }
            });

            // Reorder DOM elements
            cards.forEach(card => container.appendChild(card));
            updateSortInfo();
        }

        // Summary table sorting
        let tableSort = { col: 0, asc: true };

        function sortTable(colIndex, type) {
            const tbody = document.getElementById('summaryTableBody');
            const rows = Array.from(tbody.querySelectorAll('tr'));

            // Toggle direction if same column
            if (tableSort.col === colIndex) {
                tableSort.asc = !tableSort.asc;
            } else {
                tableSort.col = colIndex;
                tableSort.asc = true;
            }

            // Update header indicators
            document.querySelectorAll('.summary-table th').forEach((th, i) => {
                th.classList.remove('sorted');
                th.querySelector('.sort-arrow').textContent = '↕';
            });
            const activeHeader = document.querySelector(`.summary-table th[data-col="${colIndex}"]`);
            activeHeader.classList.add('sorted');
            activeHeader.querySelector('.sort-arrow').textContent = tableSort.asc ? '↑' : '↓';

            rows.sort((a, b) => {
                const aCell = a.cells[colIndex].textContent.trim();
                const bCell = b.cells[colIndex].textContent.trim();

                let aVal, bVal;

                if (type === 'string') {
                    aVal = aCell.toLowerCase();
                    bVal = bCell.toLowerCase();
                    return tableSort.asc ? aVal.localeCompare(bVal) : bVal.localeCompare(aVal);
                } else if (type === 'size') {
                    aVal = parseSizeToBytes(aCell);
                    bVal = parseSizeToBytes(bCell);
                } else if (type === 'params') {
                    aVal = parseParams(aCell);
                    bVal = parseParams(bCell);
                } else {
                    aVal = parseFloat(aCell) || 0;
                    bVal = parseFloat(bCell) || 0;
                }

                return tableSort.asc ? aVal - bVal : bVal - aVal;
            });

            rows.forEach(row => tbody.appendChild(row));
        }

        function parseSizeToBytes(sizeStr) {
            const match = sizeStr.match(/^([\d.]+)\s*(KB|MB|GB|TB)?/i);
            if (!match) return 0;
            const num = parseFloat(match[1]);
            const unit = (match[2] || '').toUpperCase();
            const multipliers = { KB: 1024, MB: 1024**2, GB: 1024**3, TB: 1024**4 };
            return num * (multipliers[unit] || 1);
        }

        function parseParams(paramStr) {
            const match = paramStr.match(/^([\d.]+)\s*([KMB])?/i);
            if (!match) return 0;
            const num = parseFloat(match[1]);
            const suffix = (match[2] || '').toUpperCase();
            const multipliers = { K: 1000, M: 1000000, B: 1000000000 };
            return num * (multipliers[suffix] || 1);
        }

        // Populate architecture filter dropdown
        function populateArchFilter() {
            const cards = document.querySelectorAll('details.model-card[data-name]');
            const archs = new Set();

            cards.forEach(card => {
                const arch = card.dataset.arch;
                if (arch && arch !== 'zzz') {
                    archs.add(arch);
                }
            });

            const select = document.getElementById('archFilter');
            Array.from(archs).sort().forEach(arch => {
                const option = document.createElement('option');
                option.value = arch;
                option.textContent = arch.charAt(0).toUpperCase() + arch.slice(1);
                select.appendChild(option);
            });
        }

        // Populate quantization filter dropdown
        function populateQuantFilter() {
            const cards = document.querySelectorAll('details.model-card[data-name]');
            const quants = new Set();

            cards.forEach(card => {
                const quant = card.dataset.quant;
                if (quant && quant !== 'zzz') {
                    quants.add(quant);
                }
            });

            const select = document.getElementById('quantFilter');
            Array.from(quants).sort().forEach(quant => {
                const option = document.createElement('option');
                option.value = quant;
                option.textContent = quant;
                select.appendChild(option);
            });
        }

        // Initialize
        populateArchFilter();
        populateQuantFilter();
        updateSortInfo();
        document.getElementById('filterInfo').textContent = `Showing ${document.querySelectorAll('details.model-card[data-name]').length} of ${document.querySelectorAll('details.model-card[data-name]').length} models`;
    </script>
</body>
</html>
HTMLFOOTER

    } > "$OUTPUT_FILE"

    print_success "Catalog generated successfully!"
    print_success "Output file: $OUTPUT_FILE"
    print_success "File size: $(du -h "$OUTPUT_FILE" | cut -f1)"

    # Auto-open in default browser
    if command -v xdg-open &> /dev/null; then
        print_status "Opening in default browser..."
        xdg-open "$OUTPUT_FILE" 2>/dev/null &
    elif command -v open &> /dev/null; then
        # macOS
        open "$OUTPUT_FILE"
    else
        print_success "Open in a web browser to view the interactive catalog."
    fi
}

main "$@"
