# doodlelabs

[Fish shell](https://fishshell.com) tools for managing and troubleshooting Doodle Labs Mesh Rider radios from your computer. They keep a list of your radios, then check, measure and pull logs from all of them over SSH.

For a one-page cheat sheet, see [RADIO-FUNCTIONS.md](RADIO-FUNCTIONS.md).

## Requirements

- macOS or Linux, with `fish` and `ssh`
- SSH key login as `root` on every radio
- `jq`, for `check-links` only
- Optional: `arp-scan`, `fping` or `nmap`, for faster `mesh-stations` sweeps

On macOS: `brew install fish jq fping`

To set up key login on a radio, append your public key to its authorized keys. Mesh Rider OS is based on OpenWrt, which normally keeps them in `/etc/dropbear/authorized_keys`:

```fish
cat ~/.ssh/id_ed25519.pub | ssh root@192.168.21.180 'cat >> /etc/dropbear/authorized_keys'
ssh root@192.168.21.180 uname -n    # should not ask for a password
```

## Install

```fish
git clone https://github.com/JaredR02/doodlelabs.git ~/doodlelabs
cd ~/doodlelabs
mkdir -p ~/.config/fish/functions
cp loadfuncs.fish __loadfuncs_pure.fish ~/.config/fish/functions/
```

The copy makes `loadfuncs` available in every fish session. Repeat it if those two files change.

## Quick start

```fish
cd ~/doodlelabs
loadfuncs                                    # once per fish session
set-radios 192.168.21.180 192.168.21.181     # saved, so only needed once
check-radios                                 # is everything up?
check-links                                  # are the links healthy?
```

There are two kinds of file here:

- **Functions**, loaded by `loadfuncs` and run by name: `check-radios`
- **Scripts**, run by path from the repo folder: `./mesh-report.fish`

## Managing the radio list

The list lives in `$radios`, a fish universal variable, so it survives restarts and is shared by all your fish sessions.

| Command | What it does |
|---|---|
| `set-radios <ip> [ip ...]` | Replace the whole list |
| `add-radio <ip> [ip ...]` | Add radios |
| `remove-radio <ip> [ip ...]` | Remove radios |
| `clear-radios` | Erase the list |
| `echo $radios` | Show the list |

## Functions

### check-radios

Pings and SSHes into every radio in the list. Shows ping time, SSH status, MAC, number of peers, uptime and hostname, then which peers each radio sees.

```fish
check-radios
```

### check-links

Shows every link from each radio, with signal (RSSI), packet loss (PL%), link quality (TQ), hop status, MCS and time since the peer was last heard. A `~` before a peer's IP means it was inferred from a neighbouring MAC address.

```fish
check-links
```

Problem links are flagged in the last column:

| Flag | Meaning |
|---|---|
| `weak-rssi` | Signal below -70 |
| `high-loss` | Packet loss of 30% or more |
| `low-tq` | Link quality below 150 (max 255) |
| `stale` | Nothing heard from the peer for over 1 second |

It reads `/etc/longtermlog/status.json` on the radio. A radio without that file is shown as `** unreachable **` even if it is up.

### mesh-stations

Sweeps a subnet, then lists the IP and MAC of the devices found. It does not use `$radios`.

```fish
mesh-stations -s 192.168.21.0/24                       # IPs and MACs
mesh-stations -s 192.168.21.0/24 -r 192.168.21.180     # also which radio each is behind
```

| Option | Meaning | Default |
|---|---|---|
| `-s`, `--subnet` | Subnet to sweep | `192.168.22.0/24` |
| `-r`, `--radio` | Radio to ask for the mesh topology | none |
| `-u`, `--user` | SSH user on that radio | `root` |
| `-i`, `--interface` | Network interface, used only by `arp-scan` | automatic |
| `-N`, `--no-sweep` | Skip the sweep and use the existing ARP cache | off |

- Without `-r`, the `BEHIND` column always says `direct`, so ignore it.
- The output is your computer's whole ARP table, so devices on other subnets can appear too.
- `arp-scan` is used only if `sudo` works without a password prompt.

## Scripts

### linkwatch.fish

Watches one radio live: noise, peak noise, activity, and the route to one neighbour. Press Ctrl-C to stop.

```fish
./linkwatch.fish -r 192.168.21.180 -m 2b:9f
```

| Option | Meaning | Default |
|---|---|---|
| `-r`, `--radio` | Radio to watch. Always needed unless running on a radio itself | none |
| `-m`, `--mac` | Last part of the neighbour's MAC | `2b:9f` |
| `-i`, `--interval` | Seconds between samples | `1` |
| `-u`, `--user` | SSH user | `root` |
| `-f`, `--file` | Link state file on the radio | `/tmp/linkstate_current.json` |

The radio's Link Status Log service must be running to get the noise figures.

### mesh-report.fish

Samples every radio at the start and end of a time window, then reports the transmit rate in Mbps and the share of time the channel was busy, receiving and transmitting. The default window is 30 seconds.

```fish
./mesh-report.fish 60
```

It measures existing traffic and does not generate any, so start your own traffic first to test capacity. Reports are saved in `logs/`.

### pull-logs.fish

Downloads `/etc/longtermlog` from every radio into `logs/<UTC time>/<radio ip>/`, and prints the size and status for each.

```fish
./pull-logs.fish
```

### set-radios-time.fish

Sets every radio's clock to your computer's current time, in UTC. This changes the radios. Run it before collecting logs so their timestamps line up.

```fish
./set-radios-time.fish
```

## Troubleshooting

| Problem | Try |
|---|---|
| `Unknown command: loadfuncs` | Do the copy step in [Install](#install) |
| `Unknown command: check-radios` | Run `loadfuncs` from the repo folder |
| `no radios set` | Run `set-radios` with your radio IPs |
| SSH shows `FAIL` | Run `ssh root@<ip>`. If it asks for a password, set up key login |
| Ping `DOWN` but SSH `ok` | The ping was lost, blocked or took over 1 second. Run it again |
| Nothing answers over Ethernet | Give your computer an address on the radio's subnet, as shown below |

To reach `192.168.11.180` from a Mac, pick an unused address on the same subnet:

```fish
sudo ifconfig en7 alias 192.168.11.77 255.255.255.0
```

Replace `en7` with your Ethernet adapter, which `ifconfig` will list. The alias is temporary.

## Adding your own

Put a function in a new `.fish` file here and `loadfuncs` will pick it up. It skips files that are executable, start with `#!`, or have code outside a function, so make standalone scripts executable with `chmod +x`. Use `loadfuncs -n` to preview what would load.

`logs/`, `Archive/` and zip or tar.gz files are ignored by git.
