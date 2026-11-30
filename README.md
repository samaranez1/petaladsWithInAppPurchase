## AAR files

The plugin ships two builds in `addons/GodotPetal/bin/`:

- `GodotPetal-debug.aar`: used for debug exports and testing
  on a device. Includes debug info and verbose logging.
- `GodotPetal-release.aar`: used for release exports. Optimized
  for production, with minimal logging.

Godot selects the correct file automatically based on your
export mode. Keep both files in the `bin/` folder.
Before publishing a release build, replace the test ad unit
IDs with your real Petal Ads unit IDs.


# GodotPetal

Godot 4.7.2 Android v2 plugin for Huawei Petal Ads and In-App Purchases.

## Layout

```text
plugin/                         Kotlin Android library source
addons/GodotPetal/              Godot export plugin + GDScript API + packaged AARs
demo/                           minimal Godot project
.github/workflows/              CI build for debug/release AARs
```

## Verified versions

| Dependency | Version |
| --- | --- |
| Godot Android library | `4.7.2.stable` |
| Petal Ads SDK (`ads-prime`) | `3.4.91.300` |
| Huawei IAP | `6.13.0.300` |
| AGC plugin | `1.9.6.300` |

## Build

The plugin uses the Godot Android v2 plugin architecture and requires JDK 17 and Android SDK 36.

```bash
gradle --no-daemon :plugin:assemble
```

The Gradle tasks copy `GodotPetal-debug.aar` and `GodotPetal-release.aar` into
`addons/GodotPetal/bin/` and then mirror the addon into `demo/addons/GodotPetal/`.
The CI workflow performs the same build and uploads the addon as an artifact.

## Install

1. Build the AARs or download the CI artifact.
2. Copy `addons/GodotPetal/` into your Godot project.
3. Enable **GodotPetal** in **Project Settings → Plugins**.
4. Install the Android build template and enable **Use Gradle Build** in the Android export preset.
5. Copy `agconnect-services.json` from AppGallery Connect to the project root, or to
   `res://addons/GodotPetal/agconnect-services.json`. A placeholder is provided as
   `agconnect-services.json.example`.
6. Configure Petal Ads ad units and Huawei IAP products in AppGallery Connect.
7. Export for Android. The export plugin adds the Huawei Maven repo, remote dependencies,
   AGC Gradle plugin, required permissions, and copies the AGC config into the generated
   Android Gradle project.

Never commit a real `agconnect-services.json` with secrets.

## GDScript API

Attach `addons/GodotPetal/GodotPetal.gd` as a node, or use the `GodotPetalAPI` class name.

```gdscript
var petal := GodotPetalAPI.new()
add_child(petal)

petal.ad_loaded.connect(_on_ad_loaded)
petal.ad_failed.connect(_on_ad_failed)
petal.reward_earned.connect(_on_reward_earned)
petal.products_loaded.connect(_on_products_loaded)
petal.purchase_success.connect(_on_purchase_success)
petal.purchase_failed.connect(_on_purchase_failed)
petal.purchase_restored.connect(_on_purchase_restored)
petal.purchase_canceled.connect(_on_purchase_canceled)
petal.purchase_consumed.connect(_on_purchase_consumed)

petal.init()
petal.load_banner()
petal.show_interstitial()
petal.show_rewarded()

petal.query_products(PackedStringArray(["Consumable_1"]))
petal.purchase("Consumable_1")
petal.restore_purchases()
```

Available ad methods:

| Method | Description |
| --- | --- |
| `init()` | Initializes the Petal Ads SDK. |
| `load_banner(unit_id)` | Adds and loads a bottom banner. |
| `show_banner()` / `hide_banner()` / `destroy_banner()` | Controls the banner view. |
| `load_interstitial(unit_id)` | Loads an interstitial ad. |
| `show_interstitial(unit_id)` | Shows a loaded ad, or loads then shows the default/test ad. |
| `load_rewarded(unit_id)` | Loads a rewarded ad. |
| `show_rewarded(unit_id)` | Shows a loaded ad, or loads then shows the default/test ad. |

Available IAP methods:

| Method | Description |
| --- | --- |
| `query_products(ids, price_type)` | Queries product details. Defaults to consumable. |
| `purchase(id, price_type)` | Starts a purchase. Defaults to consumable. |
| `consume(token)` | Confirms delivery of a consumable purchase. |
| `restore_purchases()` | Queries owned consumables, non-consumables, and subscriptions. |

Price types: `0` consumable, `1` non-consumable, `2` subscription.

Available signals:

| Signal | Arguments |
| --- | --- |
| `ad_loaded` | `type: String` |
| `ad_failed` | `type: String, code: int` |
| `reward_earned` | `type: String, amount: int` |
| `products_loaded` | `products: Array` |
| `purchase_success` | `data: Dictionary` |
| `purchase_failed` | `code: int` |
| `purchase_restored` | `data: Dictionary` |
| `purchase_canceled` | no arguments |
| `purchase_consumed` | `token: String` |

`purchase_success` and `purchase_restored` payloads contain the raw `inAppPurchaseData` string,
signature data where available, parsed product ID, purchase token, price type, and
`verified: false`. `purchase_consumed` carries the consumed token. The plugin does not perform
signature verification because no IAP public key is configured. Verify the signature and
product data on your server before delivering goods, then call `consume(token)` for consumables.

## Test ad unit IDs

| Format | ID |
| --- | --- |
| Banner | `testw6vs28auh3` |
| Interstitial | `testb4znbuh3n2` |
| Rewarded | `testx9dtjwj8hp` |

Replace all test IDs with real Petal Ads ad unit IDs before release.

## Demo

Open `demo/project.godot` with Godot 4.7.2. The demo runs on desktop but the plugin singleton
only exists in Android exports. Use the Android export preset with Gradle build enabled.
The demo includes ads controls plus product query, purchase, restore, and consume controls.

## Source verification

The repository was checked without launching Godot:

- Kotlin singleton, ad controller, IAP controller, manifest metadata, Gradle dependencies, and Maven repo are present.
- GDScript method names match the `@UsedByGodot` Kotlin methods.
- Registered Godot signals match the wrapper signal handlers.
- IAP activity result parsing, login/agreement resolution, restore, and consume paths are present.
- Export plugin paths match the generated AAR filenames.
- No AdMob or placeholder TODO references remain in the new plugin files.
