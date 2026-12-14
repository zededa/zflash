# EVE-OS release list

`eve-os.json` lists the EVE-OS releases that EVE Imager offers for download.
The app loads it when it starts, from the `zflash` branch of this repository
(`OSLIST_URL` in `src/config.h`):

    https://raw.githubusercontent.com/zededa/zflash/refs/heads/zflash/eve-releases/eve-os.json

so a release is added or removed by updating the file on that branch. No new
app build is needed.

## Format

The file uses the Raspberry Pi Imager `os_list` layout: a tree of entries
where an entry with `subitems` is a group, and an entry with `url` is an image.

```json
{
  "os_list": [
    {
      "name": "EVE-OS 17.0.1-lts",
      "description": "EVE 17.0.1-lts images for all platforms",
      "icon": "https://.../eve.png",
      "subitems": [
        {
          "name": "EVE-OS 17.0.1-lts for x86_64",
          "description": "EVE RAW installer generic image for x86 64-bit devices",
          "icon": "https://.../eve.png",
          "url": "https://github.com/lf-edge/eve/releases/download/17.0.1-lts/amd64.kvm.generic.installer.raw.zst",
          "image_download_size": 403313161,
          "extract_size": 8589934592,
          "extract_sha256": "1a18e1c0...",
          "release_date": "2026-11-06",
          "devices": ["amd64"],

          "iso_url": "https://github.com/lf-edge/eve/releases/download/17.0.1-lts/amd64.kvm.generic.installer.iso",
          "iso_size": 650117120,
          "net_tar_url": "https://github.com/lf-edge/eve/releases/download/17.0.1-lts/amd64.kvm.generic.installer-net.tar",
          "net_tar_size": 662179840
        }
      ]
    }
  ]
}
```

Groups can be nested (e.g. an "NVIDIA Jetson Platform" group inside a
release); EVE Imager reads every image in the tree.

### How EVE Imager reads an image entry

| Field | Use |
|---|---|
| `url` | The image to download and write. Required. |
| (from `url`) | The **version** is the release tag in `.../releases/download/<tag>/<file>` (otherwise the top-level group name, `EVE-OS <version>`). Tags of the form `X.Y.Z-lts` are LTS releases; the app lists the newest patch of each LTS line. **Architecture, hypervisor and platform** come from the file name, `<arch>.<hypervisor>.<platform>.installer.*` (e.g. `arm64.kvm.nvidia-jp5.installer.raw.zst`). |
| `image_download_size` | Size of the file at `url`, in bytes. |
| `extract_size` | Size of the image as written to the drive, in bytes: the drive must be at least this large. For a compressed image (`.zst`) it is the decompressed size; if it is missing, the app reads it from the zstd frame header. |
| `extract_sha256` | SHA-256 of the image as written to the drive (decompressed). The written image is checked against it. Optional. |
| `release_date` | `YYYY-MM-DD`; orders releases that are not LTS. |
| `iso_url`, `iso_size` | Optional. The installer ISO of the same image, offered under **Save to file** (e.g. for network installation). |
| `net_tar_url`, `net_tar_size` | Optional. The network boot archive (`installer-net.tar`) of the same image, offered under **Save to file**. |

`name`, `description`, `icon`, `devices`, `init_format` and `random` are kept
for compatibility with the `os_list` format; EVE Imager names the image itself
from its version, architecture, hypervisor and platform.

When a release has an image in several formats for one
architecture/hypervisor/platform, list one entry; if there are several, the
app prefers `.raw.zst` over `.raw` over `.iso`.
