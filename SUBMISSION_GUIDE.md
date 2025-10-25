# 🚀 HNG Stage 2 DevOps Submission Guide

This guide will help you complete and submit your assignment.

---

## ✅ Pre-Submission Checklist

### Part A: Blue/Green Deployment Files

- [x] `docker-compose.yml` - Complete ✓
- [x] `nginx.conf.template` - Complete ✓
- [x] `docker-entrypoint.sh` - Complete ✓
- [x] `README.md` - Complete ✓
- [x] `DECISION.md` - Complete ✓
- [x] `.env` file - Created ✓ (not committed to Git)
- [x] `.gitignore` - Complete ✓
- [x] Test script - Complete ✓

### Part B: Research Document

- [x] `PART_B_RESEARCH.md` - Complete ✓
- [ ] Google Docs version - **YOU NEED TO DO THIS**

---

## 📝 Step 1: Test Your Deployment Locally

### Start the Services

```powershell
# Pull the images (this might take a few minutes)
docker pull ghcr.io/hngprojects/hng_task_2_devops/hng_task_2_devops:latest

# Start all services
docker-compose up -d

# Check if all containers are running
docker-compose ps
```

Expected output:
```
NAME          IMAGE                          STATUS         PORTS
app_blue      ghcr.io/hngprojects/...        Up (healthy)   0.0.0.0:8081->3000/tcp
app_green     ghcr.io/hngprojects/...        Up (healthy)   0.0.0.0:8082->3000/tcp
nginx_proxy   nginx:alpine                   Up             0.0.0.0:8080->80/tcp
```

### Verify Blue is Active

```powershell
# Test main endpoint (through Nginx)
curl.exe -i http://localhost:8080/version
```

Look for these headers:
```
HTTP/1.1 200 OK
X-App-Pool: blue
X-Release-Id: v1.0.0-blue
```

### Test Failover

```powershell
# 1. Trigger chaos on Blue
curl.exe -X POST "http://localhost:8081/chaos/start?mode=error"

# 2. Verify automatic failover to Green
curl.exe -i http://localhost:8080/version
```

Now you should see:
```
HTTP/1.1 200 OK
X-App-Pool: green
X-Release-Id: v1.0.0-green
```

### Test Multiple Requests (Should All Succeed)

```powershell
# Run 10 requests - all should return 200
for ($i=1; $i -le 10; $i++) {
    $response = curl.exe -s -o null -w "%{http_code}" http://localhost:8080/version
    Write-Host "Request $i : $response"
}
```

All should show `200`.

### Stop Chaos

```powershell
curl.exe -X POST "http://localhost:8081/chaos/stop"
```

### View Logs (Optional)

```powershell
# All services
docker-compose logs -f

# Specific service
docker-compose logs -f nginx
```

### Stop Services (When Done Testing)

```powershell
docker-compose down
```

---

## 📄 Step 2: Create Google Docs for Part B

### Option 1: Copy and Paste (Recommended)

1. **Open Google Docs**: Go to [docs.google.com](https://docs.google.com)

2. **Create New Document**: Click "Blank document"

3. **Copy Content**: 
   - Open `PART_B_RESEARCH.md` in your editor
   - Copy all content (Ctrl+A, Ctrl+C)
   - Paste into Google Doc (Ctrl+V)

4. **Format the Document**:
   - Title: "Part B: Infrastructure Setup & CLI Flow for Backend.im"
   - Add your name at the top
   - Fix any formatting issues (headings, code blocks, etc.)
   - Make code blocks look nice using `Courier New` font

5. **Make it Public**:
   - Click "Share" button (top right)
   - Change "Restricted" to "Anyone with the link"
   - Set permission to "Viewer"
   - Click "Copy link"
   - Save this link for submission!

### Option 2: Upload Markdown

1. Convert the `.md` file to `.docx` first (use Pandoc or online converter)
2. Upload to Google Docs
3. Follow steps 4-5 above

### ⚠️ Important

- **DO NOT forget to make it public!** The grader needs to access it.
- **Test the link** in an incognito/private browser window to verify access.

---

## 🔧 Step 3: Prepare GitHub Repository

### Create GitHub Repository

1. Go to [github.com](https://github.com)
2. Click "New repository" (green button)
3. Repository settings:
   - Name: `hng13-stage2-devops` (or any name you prefer)
   - Description: "HNG Stage 2 DevOps Challenge - Blue/Green Deployment"
   - Make it **Public**
   - Don't initialize with README (we already have one)
4. Click "Create repository"

### Add All Files to Git

```powershell
# Check status
git status

# Add all files except .env (already in .gitignore)
git add .

# Check what will be committed
git status
```

You should see:
```
Changes to be committed:
  new file:   .gitignore
  new file:   DECISION.md
  new file:   PART_B_RESEARCH.md
  new file:   README.md
  new file:   SETUP.md
  new file:   SUBMISSION_GUIDE.md
  new file:   docker-compose.yml
  new file:   docker-entrypoint.sh
  new file:   nginx.conf.template
  new file:   test-failover.sh
```

**⚠️ Make sure `.env` is NOT in the list!** (It should be ignored)

### Commit Your Changes

```powershell
git commit -m "Complete HNG Stage 2 DevOps Challenge - Blue/Green Deployment with Nginx"
```

### Push to GitHub

```powershell
# Replace YOUR_USERNAME and YOUR_REPO with your actual GitHub username and repo name
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPO.git

# Push to GitHub
git branch -M main
git push -u origin main
```

If prompted for credentials:
- Username: Your GitHub username
- Password: Use a **Personal Access Token** (not your password)
  - Generate token at: https://github.com/settings/tokens
  - Select scopes: `repo` (full control)

### Verify on GitHub

1. Go to your repository URL: `https://github.com/YOUR_USERNAME/YOUR_REPO`
2. Check that all files are there
3. Click on README.md to verify it displays correctly
4. **Copy your repository URL** - you'll need it for submission!

---

## 📤 Step 4: Submit on Slack

### Gather Required Information

Before submitting, have these ready:

1. **Full Name**: [Your legal name]
2. **Slack Display Name**: [Your name in HNG Slack]
3. **IP Address**: Get it from [https://whatismyipaddress.com](https://whatismyipaddress.com)
4. **GitHub Repo URL**: `https://github.com/YOUR_USERNAME/YOUR_REPO`
5. **Google Doc Link**: The link you copied in Step 2

### Submit via Slack

1. Open HNG Slack workspace
2. Go to the **#stage-2-devops** channel
3. Type the command: `/stage-two-devops`
4. Fill in the form that appears:
   - Full Name
   - Slack Display Name
   - IP Address
   - GitHub Repo URL (format: `https://github.com/username/repo`)
   - Google Doc Link (make sure it's accessible!)
5. **Double-check everything** before submitting
6. Click "Submit"

### ⚠️ Important Notes

- **Only 1 attempt allowed** - make sure everything is correct!
- **Deadline**: 11:59 PM GMT, 29th October 2025
- **No late submissions** accepted
- **Verify your Google Doc link** works in incognito mode before submitting

---

## ✅ Final Verification Checklist

Before you hit submit, verify:

### Local Testing
- [ ] `docker-compose up -d` starts all services successfully
- [ ] `curl http://localhost:8080/version` returns 200 with `X-App-Pool: blue`
- [ ] Chaos mode triggers automatic failover to Green
- [ ] Multiple requests during failover all return 200
- [ ] Headers show correct pool (blue/green) and release ID

### GitHub Repository
- [ ] Repository is **public** (not private)
- [ ] All required files are committed and pushed
- [ ] `.env` file is **NOT** committed (check .gitignore)
- [ ] README.md displays correctly on GitHub
- [ ] Repository URL is correct format: `https://github.com/username/repo`

### Part B Google Doc
- [ ] Document is complete with all sections
- [ ] Link sharing is set to "Anyone with the link can view"
- [ ] Tested link in incognito/private browser window
- [ ] Link is the full shareable link (not shortened)

### Slack Submission
- [ ] All information is ready (name, IP, URLs)
- [ ] GitHub URL format is correct
- [ ] Google Doc URL is correct and accessible
- [ ] Ready to submit (only 1 attempt!)

---

## 🎉 You're Ready to Submit!

Once all checkboxes above are checked:

1. Go to #stage-2-devops channel
2. Run `/stage-two-devops`
3. Fill in the form carefully
4. Submit!

**Good luck, Cool Keeds! 🚀**

---

## 🆘 Common Issues and Solutions

### Docker Issues

**Problem**: Port already in use
```powershell
# Solution: Stop conflicting services
netstat -ano | findstr ":8080"
# Kill the process using that port, or change ports in docker-compose.yml
```

**Problem**: Images won't pull
```powershell
# Solution: Check internet connection and Docker hub access
docker pull ghcr.io/hngprojects/hng_task_2_devops/hng_task_2_devops:latest
```

**Problem**: Containers not healthy
```powershell
# Solution: Check logs
docker-compose logs app_blue
docker-compose logs app_green
```

### Git Issues

**Problem**: Authentication failed
```
# Solution: Use Personal Access Token instead of password
# Generate at: https://github.com/settings/tokens
```

**Problem**: .env file was committed
```powershell
# Solution: Remove it from Git
git rm --cached .env
git commit -m "Remove .env file"
git push
```

### Failover Issues

**Problem**: Failover not working
```powershell
# Solution: Check Nginx config and logs
docker-compose logs nginx
docker exec -it nginx_proxy cat /etc/nginx/nginx.conf
```

**Problem**: Headers not showing
```powershell
# Solution: Use -i flag with curl
curl.exe -i http://localhost:8080/version
# Not just: curl.exe http://localhost:8080/version
```

---

## 📞 Need Help?

- Review the main `README.md` for detailed documentation
- Check `DECISION.md` for technical explanations
- Review `SETUP.md` for quick setup guide
- Ask in the HNG Slack #stage-2-devops channel

---

**Last Updated**: October 25, 2025  
**Submission Deadline**: 11:59 PM GMT, October 29, 2025

**You got this! 🎯**

