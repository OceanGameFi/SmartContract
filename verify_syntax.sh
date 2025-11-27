#!/bin/bash

# Simple syntax verification script
# Checks for common Move syntax issues

echo "Verifying Move contract syntax..."
echo ""

ERRORS=0

# Check for basic syntax patterns
for file in sources/*.move tests/*.move; do
    if [ -f "$file" ]; then
        echo "Checking $file..."

        # Check for balanced braces
        OPEN_BRACES=$(grep -o "{" "$file" | wc -l)
        CLOSE_BRACES=$(grep -o "}" "$file" | wc -l)

        if [ "$OPEN_BRACES" != "$CLOSE_BRACES" ]; then
            echo "  ❌ Unbalanced braces: { count=$OPEN_BRACES, } count=$CLOSE_BRACES"
            ERRORS=$((ERRORS + 1))
        fi

        # Check for balanced parentheses
        OPEN_PARENS=$(grep -o "(" "$file" | wc -l)
        CLOSE_PARENS=$(grep -o ")" "$file" | wc -l)

        if [ "$OPEN_PARENS" != "$CLOSE_PARENS" ]; then
            echo "  ❌ Unbalanced parentheses: ( count=$OPEN_PARENS, ) count=$CLOSE_PARENS"
            ERRORS=$((ERRORS + 1))
        fi

        # Check module declaration
        if ! grep -q "^module smart_contract::" "$file"; then
            echo "  ⚠️  No module declaration found"
        fi

        # Check for common typos
        if grep -q "publc " "$file"; then
            echo "  ❌ Typo found: 'publc' (should be 'public')"
            ERRORS=$((ERRORS + 1))
        fi

        if grep -q "mudule " "$file"; then
            echo "  ❌ Typo found: 'mudule' (should be 'module')"
            ERRORS=$((ERRORS + 1))
        fi

        if [ $ERRORS -eq 0 ]; then
            echo "  ✓ Basic syntax checks passed"
        fi
        echo ""
    fi
done

if [ $ERRORS -eq 0 ]; then
    echo "✓ All basic syntax checks passed!"
    echo ""
    echo "Note: Full compilation requires the OneChain CLI"
    echo "To build with OneChain:"
    echo "  1. Build OneChain CLI:"
    echo "     cd ../onechain"
    echo "     cargo build --release --bin one_chain"
    echo ""
    echo "  2. Build contracts:"
    echo "     one_chain move build"
    echo ""
    echo "  3. Run tests:"
    echo "     one_chain move test"
    echo ""
    echo "OneChain Resources:"
    echo "  - GitHub: https://github.com/one-chain-labs/onechain"
    echo "  - Docs: https://docs.onelabs.cc"
    echo "  - Devnet RPC: https://rpc-devnet.onelabs.cc:443"
    echo ""
    exit 0
else
    echo "❌ Found $ERRORS syntax errors"
    exit 1
fi
