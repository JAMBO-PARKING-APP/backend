import hashlib
import json

from rest_framework.renderers import JSONRenderer
from rest_framework.response import Response

from apps.parking.models import ParkingCommand


def command_request(request, action):
    key = request.data.get('idempotency_key') or request.headers.get('Idempotency-Key')
    if not key:
        return None

    payload = request.data.copy()
    payload.pop('idempotency_key', None)
    fingerprint = hashlib.sha256(
        json.dumps(payload, sort_keys=True, default=str).encode()
    ).hexdigest()
    return key, action, fingerprint


def replay_command(user, command_request_data):
    if command_request_data is None:
        return None

    key, action, fingerprint = command_request_data
    command = ParkingCommand.objects.filter(
        user=user,
        idempotency_key=key,
    ).first()
    if command is None:
        return None
    if command.action != action or command.request_fingerprint != fingerprint:
        return Response(
            {'error': 'Idempotency key was already used for a different request.'},
            status=409,
        )
    return Response(command.response_data, status=command.response_status)


def record_command(
    user,
    command_request_data,
    response_data,
    response_status,
    parking_session=None,
):
    if command_request_data is None:
        return

    key, action, fingerprint = command_request_data
    normalized_response = json.loads(JSONRenderer().render(response_data))
    ParkingCommand.objects.create(
        user=user,
        idempotency_key=key,
        action=action,
        request_fingerprint=fingerprint,
        parking_session=parking_session,
        response_status=response_status,
        response_data=normalized_response,
    )
