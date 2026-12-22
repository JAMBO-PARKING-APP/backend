import uuid
from django.http import HttpResponse
from django.template.loader import render_to_string
from django.views.decorators.csrf import csrf_exempt
from django.utils.decorators import method_decorator
from rest_framework import status, generics
from rest_framework.permissions import IsAuthenticated, AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView
from apps.common.constants import TransactionStatus
from .models import PaymentMethod, Transaction, Invoice
from .serializers import PaymentMethodSerializer, TransactionSerializer
from .services import PaymentService

class PaymentMethodListView(generics.ListAPIView):
    serializer_class = PaymentMethodSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return PaymentMethod.objects.filter(user=self.request.user, is_active=True)

class InitPaymentView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        session_id = request.data.get('session_id')
        payment_method_id = request.data.get('payment_method_id')
        
        try:

            idempotency_key = str(uuid.uuid4())
            result = PaymentService.initialize_payment(
                user=request.user,
                session_id=session_id,
                payment_method_id=payment_method_id,
                idempotency_key=idempotency_key
            )
            
            return Response(result, status=status.HTTP_201_CREATED)
            
        except Exception as e:
            return Response({'error': str(e)}, status=status.HTTP_400_BAD_REQUEST)

@method_decorator(csrf_exempt, name='dispatch')
class PaymentWebhookView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        try:
            PaymentService.process_webhook(request.body, request.META.get('HTTP_STRIPE_SIGNATURE'))
            return Response({'status': 'success'})
        except Exception as e:
            return Response({'error': str(e)}, status=status.HTTP_400_BAD_REQUEST)

class TransactionHistoryView(generics.ListAPIView):
    serializer_class = TransactionSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return Transaction.objects.filter(user=self.request.user).order_by('-created_at')

class DownloadInvoiceView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request, transaction_id):
        try:
            transaction = Transaction.objects.get(
                id=transaction_id,
                user=request.user,
                status=TransactionStatus.COMPLETED
            )
            
            invoice = Invoice.objects.filter(transaction=transaction).first()
            if invoice is None:
                return Response({'error': 'Invoice not found'}, status=status.HTTP_404_NOT_FOUND)

            if invoice.pdf_file:
                response = HttpResponse(invoice.pdf_file.read(), content_type='application/pdf')
                response['Content-Disposition'] = f'attachment; filename="{invoice.invoice_number}.pdf"'
                return response

            session = transaction.parking_session
            reservation = transaction.reservation
            zone = (
                session.zone if session else
                reservation.zone if reservation else
                None
            )
            vehicle = (
                session.vehicle if session else
                reservation.vehicle if reservation else
                None
            )
            country = zone.country if zone and zone.country_id else transaction.country
            html = render_to_string('payments/invoice_download.html', {
                'invoice': invoice,
                'transaction': transaction,
                'zone_name': zone.name if zone else 'Parking',
                'vehicle_plate': vehicle.license_plate if vehicle else '—',
                'currency_symbol': country.currency_symbol if country else 'UGX',
                'session': session,
                'reservation': reservation,
            })
            response = HttpResponse(html, content_type='text/html; charset=utf-8')
            response['Content-Disposition'] = (
                f'attachment; filename="{invoice.invoice_number}.html"'
            )
            return response
                
        except Transaction.DoesNotExist:
            return Response({'error': 'Transaction not found'}, status=status.HTTP_404_NOT_FOUND)