#!/bin/bash
PROJECT_DIR=~/dev/genius-v2
WEB3_DIR=~/dev/gsfc-web3
LOCALHOST_URL="http://localhost:5173"
echo "Starting Genius V2..."
echo "Killing existing Hardhat and bun processes..."
ports=(5173 8545)
for port in "${ports[@]}"; do
    pid=$(lsof -ti tcp:$port)
    if [ -n "$pid" ]; then
        echo "Killing process on port $port (PID: $pid)"
        kill -9 $pid
    else
        echo "No process found on port $port"
    fi
done
echo "Starting Hardhat node..."
osascript -e "tell application \"iTerm\"
    create window with default profile
    tell current session of current window
        write text \"cd $PROJECT_DIR && npx hardhat node\"
    end tell
end tell" &&
sleep 5 &&
echo "Deploying Contracts..."
<<<<<<< HEAD
node "$PROJECT_DIR/$DEPLOY_SCRIPT" hardhat &&
yarn hardhat run "$PROJECT_DIR/$DEPLOY_LOCAL_SCRIPT" --network localhost &&
=======
node "$PROJECT_DIR/contracts/v2/scripts/deploy-local.js" hardhat &&
yarn hardhat run "$PROJECT_DIR/contracts/v2/scripts/helpers/apply-deploy-config.js" --network localhost &&
>>>>>>> local-dev-script
echo "Starting UI..."
osascript -e "tell application \"iTerm\"
    create window with default profile
    tell current session of current window
        write text \"cd $WEB3_DIR && bun dev\"
    end tell
end tell" &&
sleep 2
open -a "Google Chrome" "$LOCALHOST_URL"
