# Radio Functions

Fish shell tools for Doodle Labs Mesh Rider radios. Most act on the saved IP list, `$radios`.

## Setup

```fish
cd ~/doodlelabs
loadfuncs        # run once per fish session
```

You need SSH key login as `root` on each radio. `check-links` also needs `jq`.

## Manage the radio list

The list is saved across sessions.

| Function | Used for | Example |
|---|---|---|
| `set-radios` | Replace the whole list | `set-radios 192.168.21.180 192.168.21.181` |
| `add-radio` | Add one or more IPs | `add-radio 192.168.12.180` |
| `remove-radio` | Remove one or more IPs | `remove-radio 192.168.12.180` |
| `clear-radios` | Erase the list | `clear-radios` |

To see the current list: `echo $radios`

## Check the mesh

| Function | Used for | Example |
|---|---|---|
| `check-radios` | See which radios are up: ping, SSH, MAC, uptime, peers | `check-radios` |
| `check-links` | Find weak links: signal, packet loss, link quality, hops | `check-links` |
| `mesh-stations` | List the IP and MAC of devices on a subnet; `-r` shows which radio each is behind | `mesh-stations -s 192.168.21.0/24 -r 192.168.21.180` |

`check-links` flags:

| Flag | Meaning |
|---|---|
| `weak-rssi` | Signal below -70 |
| `high-loss` | Packet loss of 30% or more |
| `low-tq` | Link quality below 150 (max 255) |
| `stale` | Nothing heard from the peer for over 1 second |

## Scripts

Run these from `~/doodlelabs`. `loadfuncs` does not load them.

| Script | Used for | Example |
|---|---|---|
| `linkwatch.fish` | Watch noise and the route to one neighbour live (`-m` = end of its MAC) | `./linkwatch.fish -r 192.168.21.180 -m 2b:9f` |
| `mesh-report.fish` | Measure throughput and channel use over a number of seconds | `./mesh-report.fish 60` |
| `pull-logs.fish` | Download logs from every radio into `logs/` | `./pull-logs.fish` |
| `set-radios-time.fish` | Set every radio's clock to this computer's UTC time | `./set-radios-time.fish` |

## Troubleshooting

- **`check-radios` says `DOWN` but SSH is `ok`:** the radio took over 1 second to answer the ping, or the ping was lost or blocked. Run it again.
- **Radio won't answer pings over Ethernet:** check that your computer has an address on the radio's subnet. For example, to reach `192.168.11.180`, using an address nothing else has:

  ```
  sudo ifconfig en7 alias 192.168.11.77 255.255.255.0
  ```

  `en7` is the USB Ethernet adapter and may change. The alias is temporary.
