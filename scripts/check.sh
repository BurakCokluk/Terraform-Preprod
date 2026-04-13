# Deployment tamamlandıktan sonra bu komutları çalıştır:
NGINX_IP=$(cd /Users/burakcokluk/GoogleProjelerim/terraform-preprod && terraform output -raw nginx_public_ip)

echo "🔍 Testing Nginx Endpoints"
echo "=================================="
echo ""
echo "1️⃣ Health Check:"
curl -v http://$NGINX_IP/health
echo ""
echo "---"
echo ""
echo "2️⃣ API Endpoint:"  
curl -v http://$NGINX_IP/api/
echo ""
echo "---"
echo ""
echo "3️⃣ Grafana Access:"
curl -v -L http://$NGINX_IP/grafana/ | head -30
echo ""
echo "---"
echo ""
echo "🔧 Debug Info:"
echo "Nginx IP: $NGINX_IP"
echo ""
echo "SSH to Nginx:"
gcloud compute ssh nginx-proxy-preprod --zone=europe-west4-a --project=project-7322fac8-476b-4eb9-9fc --tunnel-through-iap --command "sudo systemctl status nginx && echo '---' && ls -la /etc/nginx/sites-enabled/"