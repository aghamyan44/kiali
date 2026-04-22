helm repo add kiali https://kiali.org/helm-charts
helm repo update

kubectl create namespace kiali-operator --dry-run=client -o yaml | kubectl apply -f -

helm install kiali-operator kiali/kiali-operator \
-n kiali-operator

  Apply it:

  kubectl apply -f kiali.yaml

  Then port-forward:

  kubectl -n kiali-operator port-forward svc/kiali 20001:20001