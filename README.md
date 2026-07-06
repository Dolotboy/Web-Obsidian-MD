## Install Docker
1.  ```apt update```
2. ```apt upgrade -y```
3. ```apt install -y ca-certificates curl gnupg```
4. ```install -m 0755 -d /etc/apt/keyrings```
5. ```curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg```
6. ```chmod a+r /etc/apt/keyrings/docker.gpg```
7. ```echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" > /etc/apt/sources.list.d/docker.list```
8. ```apt update```
9. ```apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin```
10. Validate installations
  1. ```docker --version```
  2. ```docker compose version```
```bash
   Docker version 29.6.1, build 8900f1d
   Docker Compose version v5.3.0
```
## Create a vault
1. ```mkdir atlas_vault```
2. ```git clone https://github.com/Dolotboy/Web-Obsidian-MD.git atlas_vault```
3. ```cd atlas_vault```
4. ```docker compose build``` 
5. ```docker compose up -d```
6. ```docker ps```

## Troubleshooting

### Only an `xterm` window is displayed

If the container starts successfully but you only see an **xterm terminal** instead of Obsidian, the KasmVNC desktop is working correctly, but Obsidian has not been launched.

#### Symptoms

- The web interface loads successfully.
- An `xterm` terminal is displayed.
- `docker ps` reports the container as **healthy**.
- Running Obsidian manually from inside the container works.

#### Diagnosis

The LinuxServer `baseimage-kasmvnc` starts the desktop environment using **Openbox**.

By default, Openbox executes:

```text
/config/.config/openbox/autostart
```
If this file contains:
```bash
xterm
```
only a terminal window will be launched.

Although this project initially attempted to start Obsidian using an s6 service, the recommended and more reliable approach is to let Openbox launch graphical applications after the desktop session has been initialized.

Verify the current Openbox autostart
Enter the container:
```bash
docker exec -it obsidian-remote bash
```
Display the autostart file:
```bash
cat /config/.config/openbox/autostart
```
If the output is:
```bash
xterm
```
this is the reason why only a terminal is displayed.

#### Temporary fix

Replace the file with:
```bash
cat > /config/.config/openbox/autostart <<'EOF'
#!/bin/sh

obsidian --no-sandbox --disable-gpu &
EOF

chmod +x /config/.config/openbox/autostart
```
Restart the container:
```bash
docker restart obsidian-remote
```
Reload the web interface. Obsidian should now launch automatically.

Important note

Because `/config` is mounted as a persistent Docker volume, any files created inside /config during the image build are overwritten by the mounted volume on first startup.

For this reason, the autostart file must be created during container initialization, not during the Docker image build.

The recommended approach is to create or update /config/.config/openbox/autostart from a script inside /etc/cont-init.d/ if it does not already exist.

This ensures that:
- Obsidian starts automatically after every container restart.
- Existing user customizations are preserved whenever possible.
- The application starts only after the graphical desktop is fully initialized.
