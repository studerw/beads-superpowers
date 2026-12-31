The standard pattern for a long-lived, customized fork is to **never commit directly to `main`**. Keep your fork's `main` as an exact, untouched mirror of `upstream/main`, and isolate all of your changes on a dedicated long-lived branch (e.g., `custom`).

### 1. Initial Setup

Add the original repo as `upstream` and branch off `main` for your customizations:

```bash
git clone git@github.com:you/repo.git
cd repo

# Point 'upstream' to the original repo
git remote add upstream git@github.com:original-org/repo.git

# Prevent accidental pushes to upstream
git remote set-url --push upstream no_push

# Create your customization branch off main
git checkout -b custom
git push -u origin custom

```

*(Optional)* In your GitHub fork's **Settings → General → Default branch**, switch the default branch to `custom` so PRs, CI, and fresh clones default to your customized version.

---

### 2. Doing Your Own Work

Treat `custom` as your own `main`. For any new feature or tweak, branch off `custom`, then merge back into `custom`:

```bash
git checkout custom
git checkout -b feat/my-customization
# ... commit changes ...
git checkout custom
git merge feat/my-customization
git push origin custom

```

---

### 3. Syncing with Upstream

When upstream releases `16.2` (or pushes security fixes to `main`), update your mirror first, then bring those changes into `custom`.

**Step 1: Fast-forward your `main` mirror**

```bash
git fetch upstream --tags
git checkout main
git merge --ff-only upstream/main
git push origin main --tags

```

Because you never commit to `main`, `--ff-only` guarantees a clean fast-forward. (You can also click **Sync fork** in the GitHub UI to do this step.)

**Step 2: Integrate `main` into `custom`**

You have two options here depending on whether you want `upstream/main` to remain the direct parent of your commits or if you're collaborating with others:

* **Option A: Rebase (Cleanest history, upstream `main` stays the direct parent)**
Best if you are the sole maintainer (or a small team comfortable with force-pushing). It replays your custom commits directly on top of the latest `upstream/main`, making it trivial to see your exact diff against upstream (`git log main..custom`).
```bash
git checkout custom
git rebase main
# Resolve any conflicts, then:
git push --force-with-lease origin custom

```


* **Option B: Merge (No history rewriting)**
Best if multiple developers or automated deployments track `custom` and force-pushing is disruptive.
```bash
git checkout custom
git merge main
# Resolve any conflicts, then:
git push origin custom

```



*(Note: If you use `rebase`, you can also enable `git config --global rerere.enabled true` so Git remembers how you resolved recurring conflicts on the same files.)*

---

### 4. Versioning and Tags

Since upstream owns `16.1`, `16.2`, etc., namespace your own release tags so they never collide with upstream tags when you run `git fetch upstream --tags`:

* **SemVer pre-release/build style:** `16.1.0-custom.1`, `16.2.0-custom.1`
* **Prefix style:** `custom-16.1.0-1`

When upstream tags `16.2`, you sync `main`, rebase/merge `custom` onto `16.2` (or `main`), verify your build, and tag `16.2.0-custom.1`.

---

### 5. Keeping Maintenance Painless

* **Pin to release tags if `main` is unstable:** If upstream's `main` has unreleased breaking changes between `16.1` and `16.2`, rebase/merge onto the specific release tag (`git rebase 16.2`) instead of `main`.
* **Minimize diff surface area:** Put custom logic in new files, plugins, or override configs rather than editing core upstream files. Avoid running auto-formatters on upstream code.
* **Keep custom commits atomic:** If you rebase, having 5 clean, logical commits on `custom` is much easier to resolve conflicts for than 50 "wip" commits. Squash your feature branches when merging them into `custom`.