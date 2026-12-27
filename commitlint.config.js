// The commit type decides the next version, see .github/workflows/self-release.yml
module.exports = {
  extends: ['@commitlint/config-conventional'],
  ignores: [(message) => /^(feat|fix|chore)\(deps\)!?:/.test(message)],
  rules: {
    'subject-case': [0],
  },
};
