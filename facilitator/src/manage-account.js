/**
 * Help users who can't log in any more. Run it on the server:
 *   docker compose exec facilitator node src/manage-account.js reset-password <username>
 *   docker compose exec facilitator node src/manage-account.js delete <username>
 */

const readline = require('readline');
const accountService = require('./services/accountService');
const redisClient = require('./utils/redisClient');

function ask(question, isSecret) {
  const input = readline.createInterface({ input: process.stdin, output: process.stdout });
  return new Promise(resolve => {
    input.question(question, answer => {
      if (isSecret) process.stdout.write('\n');
      input.close();
      resolve(answer);
    });
    // Don't show what is typed
    if (isSecret) input._writeToOutput = () => {};
  });
}

async function run([action, username]) {
  if (action === 'reset-password' && username) {
    return accountService.resetPassword(username, await ask(`New password for ${username}: `, true));
  }
  if (action === 'delete' && username) {
    const answer = await ask(`Delete ${username} and their whole history? This can't be undone. Type the username to confirm: `);
    if (answer !== username) return { success: false, message: 'Nothing was deleted.' };
    return accountService.deleteAccount(username);
  }
  return { success: false, message: 'Usage: node src/manage-account.js reset-password|delete <username>' };
}

run(process.argv.slice(2))
  .catch(error => ({ success: false, message: error.message }))
  .then(async result => {
    console.log(result.success ? 'Done.' : result.message);
    process.exitCode = result.success ? 0 : 1;
    const client = await redisClient.getClient();
    await client.quit();
  });
