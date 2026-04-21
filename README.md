# Farm & Charm × Create Aeronautics — Compatibility Patch

Fixes a crash when **Farm & Charm** and **Create Aeronautics** are loaded together on Minecraft **1.21.1**.

> Temporary community fix while the upstream authors work on an official solution.
> Related: [letsdo-compat-addon](https://github.com/Ninjdai1/letsdo-compat-addon)

---

## The Crash

The game crashes on startup when both mods are present. The chain is:

1. Create Aeronautics calls `item.getDefaultInstance().getRarity()` on every registered item during its init phase (in `Aeronautics.java → setTooltips()`)
2. Farm & Charm has a mixin injected into `ItemStack.getRarity()` that calls `ObjectRegistry.CHICKEN_COOP_ITEM.get()`
3. If Farm & Charm hasn't finished registering its items yet when Aeronautics runs, `.get()` throws or returns `null` → **crash**

---

## What Changed

Two bugs fixed in a single method — `ItemStackMixin.java`, both Fabric and NeoForge:

```diff
 @Inject(method = "getRarity", at = @At("RETURN"), cancellable = true)
 private void farm_and_charm$modifyRarity(CallbackInfoReturnable<Rarity> cir) {
-    var farm_and_charm$stack = this.getItem().getDefaultInstance();
-    if (farm_and_charm$stack.is(ObjectRegistry.CHICKEN_COOP_ITEM.get())) {
-        CustomData data = farm_and_charm$stack.getOrDefault(DataComponents.BLOCK_ENTITY_DATA, CustomData.EMPTY);
+    // Fix 1: guard against NPE when CHICKEN_COOP_ITEM isn't registered yet
+    Item chickenCoopItem;
+    try {
+        chickenCoopItem = ObjectRegistry.CHICKEN_COOP_ITEM.get();
+    } catch (Exception e) {
+        return;
+    }
+    if (chickenCoopItem == null) return;
+
+    // Fix 2: use 'this' (the actual stack) instead of a blank default instance
+    ItemStack self = (ItemStack)(Object)this;
+    if (self.is(chickenCoopItem)) {
+        CustomData data = self.getOrDefault(DataComponents.BLOCK_ENTITY_DATA, CustomData.EMPTY);
         if (data.copyTag() != null && data.contains("BlockEntityTag")) {
             cir.setReturnValue(Rarity.COMMON);
         }
     }
 }
```

**Fix 1** — adds a `try/catch` + null check before `.get()`, so the mixin safely returns if called before Farm & Charm's items are registered. This is what causes the crash.

**Fix 2** — the original code called `this.getItem().getDefaultInstance()` (a fresh, empty copy of the item) instead of `this` (the actual `ItemStack` being queried). A default instance never has `BlockEntityTag` data, so the chicken coop rarity was silently never applied. Bonus fix.

The full patched files are in [`patch/fabric/`](patch/fabric/ItemStackMixin.java) and [`patch/neoforge/`](patch/neoforge/ItemStackMixin.java).

---

## How to Apply

### Option A — Build script

Requires: **Git** + **Java 21** + **Git Bash** (Windows) or any bash shell.

```bash
git clone https://github.com/viniengelage/farm-and-charm-patch.git
cd farm-and-charm-patch
bash build_patch.sh
```

The script clones Farm & Charm, applies the patch, builds the JAR and drops `FarmAndCharm-patched.jar` in the same folder. Replace the original mod JAR in your `mods` folder with it.

### Option B — Manual

1. Clone [Farm & Charm](https://github.com/Let-s-Do-Collection/FarmAndCharm) branch `1.21.1`
2. Replace these two files with the versions from `patch/`:
   - `fabric/src/main/java/net/satisfy/farm_and_charm/fabric/core/mixin/ItemStackMixin.java`
   - `neoforge/src/main/java/net/satisfy/farm_and_charm/neoforge/core/mixin/ItemStackMixin.java`
3. Build: `./gradlew :neoforge:build -x test`

---

## Upstream

- Farm & Charm mixin (original): [`ItemStackMixin.java @ 428872c`](https://github.com/Let-s-Do-Collection/FarmAndCharm/blob/1.21.1/fabric/src/main/java/net/satisfy/farm_and_charm/fabric/core/mixin/ItemStackMixin.java)
- Aeronautics trigger: [`Aeronautics.java → setTooltips()`](https://github.com/Creators-of-Aeronautics/Simulated-Project/blob/main/aeronautics/common/src/main/java/dev/eriksonn/aeronautics/Aeronautics.java)

---

## License

MIT — see [LICENSE](LICENSE).
Farm & Charm is © Let's Do Collection. This repo only redistributes minimal source changes for compatibility.
