from os import getenv
from flask import Flask, request, make_response, jsonify
from prometheus_flask_exporter import PrometheusMetrics, NO_PREFIX
from passlib.hash import pbkdf2_sha256
import jwt

server = Flask(__name__)
metrics = PrometheusMetrics(server, defaults_prefix=NO_PREFIX, buckets=[0.1, 0.5, 1, 1.5, 2], default_labels={"app_name": "security"})
metrics.info('app_info', 'Application info', version='1.0')

jwt_key = 'secret'
data = {
    'bob': pbkdf2_sha256.hash('qwe123')
}


def decode_token(auth_header):
    if not auth_header:
        return None, ('Missing Authorization header', 401)

    parts = auth_header.split(' ')
    if len(parts) != 2 or parts[0] != 'Bearer' or not parts[1]:
        return None, ('Invalid Authorization header', 401)

    try:
        return jwt.decode(parts[1], jwt_key, algorithms="HS256"), None
    except jwt.ExpiredSignatureError:
        return None, ('Signature expired. Please log in again.', 401)
    except jwt.InvalidTokenError:
        return None, ('Invalid token. Please log in again.', 401)


@server.route('/status', methods=['GET'])
def status():
    return {'status': 'OK'}


@server.route('/v1/user', methods=['POST'])
def register():
    if not request.json or 'login' not in request.json or 'password' not in request.json:
        return make_response(jsonify({'error': 'Bad request'})), 400

    login = request.json['login']
    password = request.json['password']

    if login in data:
        return make_response(jsonify({'error': 'User already exists'})), 409

    data[login] = pbkdf2_sha256.hash(password)
    return make_response(jsonify({'login': login}), 201)


@server.route('/v1/user', methods=['GET'])
def user_info():
    payload, error = decode_token(request.headers.get('Authorization'))
    if error:
        return make_response(jsonify({'error': error[0]})), error[1]
    return jsonify({'login': payload.get('sub')})


@server.route('/v1/token', methods=['POST'])
def login():
    if not request.json or 'login' not in request.json or 'password' not in request.json:
        return make_response(jsonify({'error': 'Bad request'})), 400

    login = request.json['login']
    password = request.json['password']

    if login not in data:
        return make_response(jsonify({'error': 'Unknown login or password'})), 401

    hash = data[login]
    if not pbkdf2_sha256.verify(password, hash):
        return make_response(jsonify({'error': 'Unknown login or password'})), 401

    return jwt.encode({'sub': login}, jwt_key, algorithm="HS256")


@server.route('/v1/token/validation', methods=['GET'])
def validate():
    payload, error = decode_token(request.headers.get('Authorization'))
    if error:
        return make_response(jsonify({'error': error[0]})), error[1]
    return jsonify(payload)


if __name__ == '__main__':
    port = int(getenv('PORT') or '8080')
    server.run(host='0.0.0.0', port=port)
