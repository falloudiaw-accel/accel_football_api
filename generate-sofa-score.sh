#!/bin/bash

echo "⚽ Création du projet API Football..."

# Nettoyer si le répertoire existe déjà
if [ -d "football-api" ]; then
    echo "⚠️  Le répertoire football-api existe déjà, suppression..."
    rm -rf football-api
fi

# Création de la structure de répertoires
mkdir -p football-api
cd football-api

echo "📁 Structure de répertoires créée..."

# Créer les répertoires un par un (compatible sh)
mkdir -p app
mkdir -p app/models
mkdir -p app/api
mkdir -p app/api/v1
mkdir -p app/services
mkdir -p app/utils
mkdir -p tests
mkdir -p docker
mkdir -p migrations
mkdir -p migrations/versions

echo "✅ Répertoires créés avec succès"

# Création des fichiers Python

# 1. app/__init__.py
cat > app/__init__.py << 'EOF'
from flask import Flask
from flask_sqlalchemy import SQLAlchemy
from flask_migrate import Migrate
from flask_cors import CORS
from app.config import Config

db = SQLAlchemy()
migrate = Migrate()

def create_app(config_class=Config):
    app = Flask(__name__)
    app.config.from_object(config_class)
    
    CORS(app)
    db.init_app(app)
    migrate.init_app(app, db)
    
    from app.api.routes import api_bp
    app.register_blueprint(api_bp, url_prefix='/api')
    
    return app
EOF
echo "✅ app/__init__.py créé"

# 2. app/config.py
cat > app/config.py << 'EOF'
import os
from dotenv import load_dotenv

load_dotenv()

class Config:
    SECRET_KEY = os.environ.get('SECRET_KEY') or 'dev-secret-key-change-in-production'
    SQLALCHEMY_DATABASE_URI = os.environ.get('DATABASE_URL') or \
        'postgresql://football_user:password@localhost:5432/football_db'
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    SOFASCORE_CACHE_TIMEOUT = int(os.environ.get('SOFASCORE_CACHE_TIMEOUT', 300))
    DEBUG = os.environ.get('FLASK_DEBUG', 'False').lower() in ('true', '1', 't')
    
class DevelopmentConfig(Config):
    DEBUG = True
    
class TestingConfig(Config):
    TESTING = True
    SQLALCHEMY_DATABASE_URI = os.environ.get('TEST_DATABASE_URL') or \
        'postgresql://test_user:password@localhost:5432/football_test_db'
    
class ProductionConfig(Config):
    DEBUG = False
EOF
echo "✅ app/config.py créé"

# 3. Modèles
cat > app/models/__init__.py << 'EOF'
from app.models.team import Team
from app.models.match import Match
from app.models.player import Player

__all__ = ['Team', 'Match', 'Player']
EOF
echo "✅ app/models/__init__.py créé"

cat > app/models/team.py << 'EOF'
from app import db
from datetime import datetime

class Team(db.Model):
    __tablename__ = 'teams'
    
    id = db.Column(db.Integer, primary_key=True)
    sofascore_id = db.Column(db.Integer, unique=True, nullable=False)
    name = db.Column(db.String(100), nullable=False)
    short_name = db.Column(db.String(50))
    country = db.Column(db.String(50))
    logo_url = db.Column(db.String(255))
    founded = db.Column(db.Integer)
    stadium = db.Column(db.String(100))
    stadium_capacity = db.Column(db.Integer)
    
    # Relations
    home_matches = db.relationship('Match', 
                                  foreign_keys='Match.home_team_id',
                                  backref='home_team_rel',
                                  lazy='dynamic')
    away_matches = db.relationship('Match', 
                                  foreign_keys='Match.away_team_id',
                                  backref='away_team_rel',
                                  lazy='dynamic')
    players = db.relationship('Player', backref='team', lazy='dynamic')
    
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    def to_dict(self):
        return {
            'id': self.id,
            'sofascore_id': self.sofascore_id,
            'name': self.name,
            'short_name': self.short_name,
            'country': self.country,
            'logo_url': self.logo_url,
            'founded': self.founded,
            'stadium': self.stadium,
            'stadium_capacity': self.stadium_capacity,
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None
        }
EOF
echo "✅ app/models/team.py créé"

cat > app/models/match.py << 'EOF'
from app import db
from datetime import datetime

class Match(db.Model):
    __tablename__ = 'matches'
    
    id = db.Column(db.Integer, primary_key=True)
    sofascore_id = db.Column(db.Integer, unique=True, nullable=False)
    home_team_id = db.Column(db.Integer, db.ForeignKey('teams.id'), nullable=False)
    away_team_id = db.Column(db.Integer, db.ForeignKey('teams.id'), nullable=False)
    
    # Score
    home_score = db.Column(db.Integer)
    away_score = db.Column(db.Integer)
    home_score_ht = db.Column(db.Integer)  # Halftime
    away_score_ht = db.Column(db.Integer)
    home_score_ft = db.Column(db.Integer)  # Fulltime
    away_score_ft = db.Column(db.Integer)
    
    # Informations du match
    competition = db.Column(db.String(100))
    round = db.Column(db.String(50))
    status = db.Column(db.String(20))  # scheduled, live, finished, postponed
    match_date = db.Column(db.DateTime, nullable=False)
    venue = db.Column(db.String(100))
    attendance = db.Column(db.Integer)
    referee = db.Column(db.String(100))
    
    # Statistiques
    possession_home = db.Column(db.Integer)  # Pourcentage
    possession_away = db.Column(db.Integer)
    shots_home = db.Column(db.Integer)
    shots_away = db.Column(db.Integer)
    shots_on_target_home = db.Column(db.Integer)
    shots_on_target_away = db.Column(db.Integer)
    corners_home = db.Column(db.Integer)
    corners_away = db.Column(db.Integer)
    fouls_home = db.Column(db.Integer)
    fouls_away = db.Column(db.Integer)
    yellow_cards_home = db.Column(db.Integer)
    yellow_cards_away = db.Column(db.Integer)
    red_cards_home = db.Column(db.Integer)
    red_cards_away = db.Column(db.Integer)
    
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    def to_dict(self):
        return {
            'id': self.id,
            'sofascore_id': self.sofascore_id,
            'home_team': self.home_team_rel.to_dict() if self.home_team_rel else None,
            'away_team': self.away_team_rel.to_dict() if self.away_team_rel else None,
            'home_score': self.home_score,
            'away_score': self.away_score,
            'competition': self.competition,
            'round': self.round,
            'status': self.status,
            'match_date': self.match_date.isoformat() if self.match_date else None,
            'venue': self.venue,
            'attendance': self.attendance,
            'referee': self.referee,
            'statistics': {
                'possession': {'home': self.possession_home, 'away': self.possession_away},
                'shots': {'home': self.shots_home, 'away': self.shots_away},
                'shots_on_target': {'home': self.shots_on_target_home, 'away': self.shots_on_target_away},
                'corners': {'home': self.corners_home, 'away': self.corners_away},
                'fouls': {'home': self.fouls_home, 'away': self.fouls_away},
                'cards': {
                    'yellow': {'home': self.yellow_cards_home, 'away': self.yellow_cards_away},
                    'red': {'home': self.red_cards_home, 'away': self.red_cards_away}
                }
            },
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None
        }
EOF
echo "✅ app/models/match.py créé"

cat > app/models/player.py << 'EOF'
from app import db
from datetime import datetime

class Player(db.Model):
    __tablename__ = 'players'
    
    id = db.Column(db.Integer, primary_key=True)
    sofascore_id = db.Column(db.Integer, unique=True, nullable=False)
    team_id = db.Column(db.Integer, db.ForeignKey('teams.id'), nullable=False)
    
    # Informations personnelles
    name = db.Column(db.String(100), nullable=False)
    full_name = db.Column(db.String(150))
    nationality = db.Column(db.String(50))
    birth_date = db.Column(db.Date)
    age = db.Column(db.Integer)
    height = db.Column(db.Integer)  # en cm
    weight = db.Column(db.Integer)  # en kg
    position = db.Column(db.String(50))  # GK, DF, MF, FW
    shirt_number = db.Column(db.Integer)
    
    # Statistiques (pour la saison)
    matches_played = db.Column(db.Integer, default=0)
    minutes_played = db.Column(db.Integer, default=0)
    goals = db.Column(db.Integer, default=0)
    assists = db.Column(db.Integer, default=0)
    yellow_cards = db.Column(db.Integer, default=0)
    red_cards = db.Column(db.Integer, default=0)
    
    # Market value
    market_value = db.Column(db.Float)
    market_value_currency = db.Column(db.String(10))
    
    photo_url = db.Column(db.String(255))
    
    created_at = db.Column(db.DateTime, default=datetime.utcnow)
    updated_at = db.Column(db.DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    def to_dict(self):
        return {
            'id': self.id,
            'sofascore_id': self.sofascore_id,
            'team_id': self.team_id,
            'name': self.name,
            'full_name': self.full_name,
            'nationality': self.nationality,
            'birth_date': self.birth_date.isoformat() if self.birth_date else None,
            'age': self.age,
            'height': self.height,
            'weight': self.weight,
            'position': self.position,
            'shirt_number': self.shirt_number,
            'statistics': {
                'matches_played': self.matches_played,
                'minutes_played': self.minutes_played,
                'goals': self.goals,
                'assists': self.assists,
                'yellow_cards': self.yellow_cards,
                'red_cards': self.red_cards
            },
            'market_value': self.market_value,
            'market_value_currency': self.market_value_currency,
            'photo_url': self.photo_url,
            'created_at': self.created_at.isoformat() if self.created_at else None,
            'updated_at': self.updated_at.isoformat() if self.updated_at else None
        }
EOF
echo "✅ app/models/player.py créé"

# 4. API Routes
cat > app/api/__init__.py << 'EOF'
# Package API
EOF
echo "✅ app/api/__init__.py créé"

cat > app/api/routes.py << 'EOF'
from flask import Blueprint, jsonify, request
from app.api.v1 import matches, teams, players

api_bp = Blueprint('api', __name__)

@api_bp.route('/')
def index():
    return jsonify({
        'message': 'Football API',
        'version': '1.0',
        'endpoints': {
            'matches': '/api/matches',
            'teams': '/api/teams',
            'players': '/api/players'
        }
    })

@api_bp.route('/health')
def health_check():
    return jsonify({'status': 'healthy'}), 200

# Register blueprints
api_bp.register_blueprint(matches.bp, url_prefix='/matches')
api_bp.register_blueprint(teams.bp, url_prefix='/teams')
api_bp.register_blueprint(players.bp, url_prefix='/players')
EOF
echo "✅ app/api/routes.py créé"

# 5. API v1
cat > app/api/v1/__init__.py << 'EOF'
# API Version 1
EOF
echo "✅ app/api/v1/__init__.py créé"

cat > app/api/v1/matches.py << 'EOF'
from flask import Blueprint, jsonify, request
from app import db
from app.models.match import Match
from app.models.team import Team
from datetime import datetime, timedelta
from sqlalchemy import or_

bp = Blueprint('matches', __name__)

@bp.route('/', methods=['GET'])
def get_matches():
    """Récupérer tous les matches avec filtres"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 20, type=int)
    status = request.args.get('status')
    competition = request.args.get('competition')
    team_id = request.args.get('team_id')
    date_from = request.args.get('date_from')
    date_to = request.args.get('date_to')
    
    query = Match.query
    
    if status:
        query = query.filter(Match.status == status)
    
    if competition:
        query = query.filter(Match.competition.ilike(f'%{competition}%'))
    
    if team_id:
        query = query.filter(
            or_(
                Match.home_team_id == team_id,
                Match.away_team_id == team_id
            )
        )
    
    if date_from:
        try:
            date_from_obj = datetime.fromisoformat(date_from.replace('Z', '+00:00'))
            query = query.filter(Match.match_date >= date_from_obj)
        except ValueError:
            return jsonify({'error': 'Invalid date_from format. Use ISO format.'}), 400
    
    if date_to:
        try:
            date_to_obj = datetime.fromisoformat(date_to.replace('Z', '+00:00'))
            query = query.filter(Match.match_date <= date_to_obj)
        except ValueError:
            return jsonify({'error': 'Invalid date_to format. Use ISO format.'}), 400
    
    matches = query.order_by(Match.match_date.desc()).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'matches': [match.to_dict() for match in matches.items],
        'total': matches.total,
        'pages': matches.pages,
        'current_page': matches.page
    })

@bp.route('/<int:match_id>', methods=['GET'])
def get_match(match_id):
    """Récupérer un match spécifique"""
    match = Match.query.get_or_404(match_id)
    return jsonify(match.to_dict())

@bp.route('/today', methods=['GET'])
def get_today_matches():
    """Récupérer les matches d'aujourd'hui"""
    today = datetime.utcnow().date()
    start_date = datetime.combine(today, datetime.min.time())
    end_date = datetime.combine(today, datetime.max.time())
    
    matches = Match.query.filter(
        Match.match_date >= start_date,
        Match.match_date <= end_date
    ).order_by(Match.match_date).all()
    
    return jsonify({'matches': [match.to_dict() for match in matches]})

@bp.route('/upcoming', methods=['GET'])
def get_upcoming_matches():
    """Récupérer les prochains matches"""
    now = datetime.utcnow()
    
    matches = Match.query.filter(
        Match.match_date >= now,
        Match.status == 'scheduled'
    ).order_by(Match.match_date).limit(20).all()
    
    return jsonify({'matches': [match.to_dict() for match in matches]})

@bp.route('/head-to-head/<int:team1_id>/<int:team2_id>', methods=['GET'])
def get_head_to_head(team1_id, team2_id):
    """Récupérer l'historique des confrontations entre deux équipes"""
    matches = Match.query.filter(
        ((Match.home_team_id == team1_id) & (Match.away_team_id == team2_id)) |
        ((Match.home_team_id == team2_id) & (Match.away_team_id == team1_id))
    ).order_by(Match.match_date.desc()).all()
    
    return jsonify({'matches': [match.to_dict() for match in matches]})
EOF
echo "✅ app/api/v1/matches.py créé"

cat > app/api/v1/teams.py << 'EOF'
from flask import Blueprint, jsonify, request
from app import db
from app.models.team import Team
from app.models.match import Match

bp = Blueprint('teams', __name__)

@bp.route('/', methods=['GET'])
def get_teams():
    """Récupérer toutes les équipes"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 20, type=int)
    country = request.args.get('country')
    name = request.args.get('name')
    
    query = Team.query
    
    if country:
        query = query.filter(Team.country.ilike(f'%{country}%'))
    
    if name:
        query = query.filter(Team.name.ilike(f'%{name}%'))
    
    teams = query.order_by(Team.name).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'teams': [team.to_dict() for team in teams.items],
        'total': teams.total,
        'pages': teams.pages,
        'current_page': teams.page
    })

@bp.route('/<int:team_id>', methods=['GET'])
def get_team(team_id):
    """Récupérer une équipe spécifique"""
    team = Team.query.get_or_404(team_id)
    return jsonify(team.to_dict())

@bp.route('/<int:team_id>/matches', methods=['GET'])
def get_team_matches(team_id):
    """Récupérer les matches d'une équipe"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 10, type=int)
    season = request.args.get('season')
    
    matches = Match.query.filter(
        (Match.home_team_id == team_id) | (Match.away_team_id == team_id)
    ).order_by(Match.match_date.desc()).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'matches': [match.to_dict() for match in matches.items],
        'total': matches.total,
        'pages': matches.pages,
        'current_page': matches.page
    })

@bp.route('/<int:team_id>/statistics', methods=['GET'])
def get_team_statistics(team_id):
    """Récupérer les statistiques d'une équipe"""
    team = Team.query.get_or_404(team_id)
    
    # Calculer les statistiques basiques
    home_matches = Match.query.filter_by(home_team_id=team_id).all()
    away_matches = Match.query.filter_by(away_team_id=team_id).all()
    all_matches = home_matches + away_matches
    
    wins = 0
    draws = 0
    losses = 0
    goals_for = 0
    goals_against = 0
    
    for match in all_matches:
        if match.status == 'finished' and match.home_score is not None and match.away_score is not None:
            if match.home_team_id == team_id:
                goals_for += match.home_score
                goals_against += match.away_score
                if match.home_score > match.away_score:
                    wins += 1
                elif match.home_score == match.away_score:
                    draws += 1
                else:
                    losses += 1
            else:
                goals_for += match.away_score
                goals_against += match.home_score
                if match.away_score > match.home_score:
                    wins += 1
                elif match.away_score == match.home_score:
                    draws += 1
                else:
                    losses += 1
    
    total_matches = wins + draws + losses
    points = wins * 3 + draws
    
    return jsonify({
        'team': team.to_dict(),
        'statistics': {
            'matches_played': total_matches,
            'wins': wins,
            'draws': draws,
            'losses': losses,
            'goals_for': goals_for,
            'goals_against': goals_against,
            'goal_difference': goals_for - goals_against,
            'points': points,
            'win_percentage': round((wins / total_matches * 100), 2) if total_matches > 0 else 0
        }
    })
EOF
echo "✅ app/api/v1/teams.py créé"

cat > app/api/v1/players.py << 'EOF'
from flask import Blueprint, jsonify, request
from app import db
from app.models.player import Player
from app.models.team import Team

bp = Blueprint('players', __name__)

@bp.route('/', methods=['GET'])
def get_players():
    """Récupérer tous les joueurs"""
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 20, type=int)
    team_id = request.args.get('team_id')
    position = request.args.get('position')
    nationality = request.args.get('nationality')
    name = request.args.get('name')
    
    query = Player.query
    
    if team_id:
        query = query.filter(Player.team_id == team_id)
    
    if position:
        query = query.filter(Player.position == position)
    
    if nationality:
        query = query.filter(Player.nationality.ilike(f'%{nationality}%'))
    
    if name:
        query = query.filter(Player.name.ilike(f'%{name}%'))
    
    players = query.order_by(Player.name).paginate(
        page=page, per_page=per_page, error_out=False
    )
    
    return jsonify({
        'players': [player.to_dict() for player in players.items],
        'total': players.total,
        'pages': players.pages,
        'current_page': players.page
    })

@bp.route('/<int:player_id>', methods=['GET'])
def get_player(player_id):
    """Récupérer un joueur spécifique"""
    player = Player.query.get_or_404(player_id)
    return jsonify(player.to_dict())

@bp.route('/top/scorers', methods=['GET'])
def get_top_scorers():
    """Récupérer les meilleurs buteurs"""
    limit = request.args.get('limit', 10, type=int)
    
    players = Player.query.order_by(Player.goals.desc()).limit(limit).all()
    
    return jsonify({'players': [player.to_dict() for player in players]})

@bp.route('/top/assists', methods=['GET'])
def get_top_assists():
    """Récupérer les meilleurs passeurs"""
    limit = request.args.get('limit', 10, type=int)
    
    players = Player.query.order_by(Player.assists.desc()).limit(limit).all()
    
    return jsonify({'players': [player.to_dict() for player in players]})

@bp.route('/team/<int:team_id>', methods=['GET'])
def get_team_players(team_id):
    """Récupérer les joueurs d'une équipe spécifique"""
    team = Team.query.get_or_404(team_id)
    
    players = Player.query.filter_by(team_id=team_id).order_by(
        Player.position, Player.shirt_number
    ).all()
    
    return jsonify({
        'team': team.to_dict(),
        'players': [player.to_dict() for player in players]
    })
EOF
echo "✅ app/api/v1/players.py créé"

# 6. Services
cat > app/services/__init__.py << 'EOF'
# Services package
EOF
echo "✅ app/services/__init__.py créé"

cat > app/services/sofascore_service.py << 'EOF'
from datetime import datetime
import logging
import time

logger = logging.getLogger(__name__)

class SofascoreService:
    def __init__(self, cache_timeout=300):
        """
        Service pour interagir avec l'API Sofascore
        
        Args:
            cache_timeout: Durée de mise en cache en secondes
        """
        # Note: L'import est fait ici pour éviter les problèmes d'import circulaire
        from sofascore_wrapper import Sofascore
        self.client = Sofascore()
        self.cache_timeout = cache_timeout
        self._cache = {}
        
    def _get_from_cache(self, key):
        """Récupérer des données du cache"""
        if key in self._cache:
            data, timestamp = self._cache[key]
            if time.time() - timestamp < self.cache_timeout:
                return data
        return None
    
    def _set_to_cache(self, key, data):
        """Stocker des données dans le cache"""
        self._cache[key] = (data, time.time())
        
    def get_matches_by_date(self, date=None):
        """
        Récupérer les matches pour une date spécifique
        
        Args:
            date: Date au format 'YYYY-MM-DD' (par défaut aujourd'hui)
            
        Returns:
            Liste des matches
        """
        if date is None:
            date = datetime.now().strftime('%Y-%m-%d')
            
        cache_key = f"matches_{date}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            matches = self.client.get_matches(date=date)
            self._set_to_cache(cache_key, matches)
            return matches
        except Exception as e:
            logger.error(f"Error fetching matches for date {date}: {e}")
            return []
    
    def get_match_details(self, match_id):
        """
        Récupérer les détails d'un match spécifique
        
        Args:
            match_id: ID du match sur Sofascore
            
        Returns:
            Détails du match
        """
        cache_key = f"match_{match_id}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            match_details = self.client.get_match_details(match_id)
            self._set_to_cache(cache_key, match_details)
            return match_details
        except Exception as e:
            logger.error(f"Error fetching match details for match_id {match_id}: {e}")
            return None
    
    def get_team_info(self, team_id):
        """
        Récupérer les informations d'une équipe
        
        Args:
            team_id: ID de l'équipe sur Sofascore
            
        Returns:
            Informations de l'équipe
        """
        cache_key = f"team_{team_id}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            team_info = self.client.get_team_info(team_id)
            self._set_to_cache(cache_key, team_info)
            return team_info
        except Exception as e:
            logger.error(f"Error fetching team info for team_id {team_id}: {e}")
            return None
    
    def get_player_info(self, player_id):
        """
        Récupérer les informations d'un joueur
        
        Args:
            player_id: ID du joueur sur Sofascore
            
        Returns:
            Informations du joueur
        """
        cache_key = f"player_{player_id}"
        cached_data = self._get_from_cache(cache_key)
        if cached_data:
            return cached_data
            
        try:
            player_info = self.client.get_player_info(player_id)
            self._set_to_cache(cache_key, player_info)
            return player_info
        except Exception as e:
            logger.error(f"Error fetching player info for player_id {player_id}: {e}")
            return None
    
    def get_live_matches(self):
        """
        Récupérer les matches en direct
        
        Returns:
            Liste des matches en direct
        """
        cache_key = "live_matches"
        cached_data = self._get_from_cache(cache_key)
        if cached_data and time.time() - self._cache[cache_key][1] < 60:  # Cache de 60s pour les matches en direct
            return cached_data
            
        try:
            live_matches = self.client.get_live_matches()
            self._set_to_cache(cache_key, live_matches)
            return live_matches
        except Exception as e:
            logger.error(f"Error fetching live matches: {e}")
            return []
    
    def search_teams(self, query):
        """
        Rechercher des équipes
        
        Args:
            query: Terme de recherche
            
        Returns:
            Liste des équipes correspondantes
        """
        try:
            results = self.client.search_teams(query)
            return results
        except Exception as e:
            logger.error(f"Error searching teams with query '{query}': {e}")
            return []
    
    def search_players(self, query):
        """
        Rechercher des joueurs
        
        Args:
            query: Terme de recherche
            
        Returns:
            Liste des joueurs correspondants
        """
        try:
            results = self.client.search_players(query)
            return results
        except Exception as e:
            logger.error(f"Error searching players with query '{query}': {e}")
            return []
EOF
echo "✅ app/services/sofascore_service.py créé"

cat > app/services/data_sync.py << 'EOF'
import logging
from datetime import datetime
from app import db
from app.models.team import Team
from app.models.match import Match
from app.models.player import Player
from app.services.sofascore_service import SofascoreService

logger = logging.getLogger(__name__)

class DataSyncService:
    def __init__(self):
        self.sofascore = SofascoreService()
        
    def sync_team(self, sofascore_team_data):
        """
        Synchroniser une équipe depuis Sofascore
        
        Args:
            sofascore_team_data: Données de l'équipe depuis Sofascore
            
        Returns:
            Instance de Team
        """
        try:
            # Rechercher si l'équipe existe déjà
            team = Team.query.filter_by(sofascore_id=sofascore_team_data['id']).first()
            
            if not team:
                team = Team(sofascore_id=sofascore_team_data['id'])
                
            # Mettre à jour les données
            team.name = sofascore_team_data.get('name', team.name)
            team.short_name = sofascore_team_data.get('shortName', team.short_name)
            team.country = sofascore_team_data.get('country', {}).get('name', team.country)
            team.logo_url = sofascore_team_data.get('logo', {}).get('url', team.logo_url)
            team.founded = sofascore_team_data.get('founded', team.founded)
            team.stadium = sofascore_team_data.get('stadium', {}).get('name', team.stadium)
            team.stadium_capacity = sofascore_team_data.get('stadium', {}).get('capacity', team.stadium_capacity)
            
            db.session.add(team)
            db.session.commit()
            
            logger.info(f"Team synchronized: {team.name} (ID: {team.id})")
            return team
            
        except Exception as e:
            db.session.rollback()
            logger.error(f"Error syncing team {sofascore_team_data.get('name')}: {e}")
            raise
    
    def sync_match(self, sofascore_match_data):
        """
        Synchroniser un match depuis Sofascore
        
        Args:
            sofascore_match_data: Données du match depuis Sofascore
            
        Returns:
            Instance de Match
        """
        try:
            # Rechercher si le match existe déjà
            match = Match.query.filter_by(sofascore_id=sofascore_match_data['id']).first()
            
            if not match:
                match = Match(sofascore_id=sofascore_match_data['id'])
            
            # Synchroniser les équipes si nécessaire
            home_team_data = sofascore_match_data.get('homeTeam')
            away_team_data = sofascore_match_data.get('awayTeam')
            
            if home_team_data:
                home_team = self.sync_team(home_team_data)
                match.home_team_id = home_team.id
                
            if away_team_data:
                away_team = self.sync_team(away_team_data)
                match.away_team_id = away_team.id
            
            # Mettre à jour les informations du match
            match.competition = sofascore_match_data.get('tournament', {}).get('name', match.competition)
            match.round = sofascore_match_data.get('roundInfo', {}).get('name', match.round)
            match.status = sofascore_match_data.get('status', {}).get('type', match.status)
            
            # Gérer la date du match
            timestamp = sofascore_match_data.get('startTimestamp')
            if timestamp:
                match.match_date = datetime.fromtimestamp(timestamp)
            
            # Mettre à jour le score
            home_score = sofascore_match_data.get('homeScore', {})
            away_score = sofascore_match_data.get('awayScore', {})
            
            match.home_score = home_score.get('current', match.home_score)
            match.away_score = away_score.get('current', match.away_score)
            match.home_score_ht = home_score.get('period1', match.home_score_ht)
            match.away_score_ht = away_score.get('period1', match.away_score_ht)
            match.home_score_ft = home_score.get('normaltime', match.home_score_ft)
            match.away_score_ft = away_score.get('normaltime', match.away_score_ft)
            
            # Synchroniser les statistiques si disponibles
            stats = sofascore_match_data.get('statistics', {})
            if stats:
                for stat in stats:
                    stat_name = stat.get('name')
                    home_value = stat.get('home')
                    away_value = stat.get('away')
                    
                    if stat_name == 'Ball possession':
                        match.possession_home = home_value
                        match.possession_away = away_value
                    elif stat_name == 'Total shots':
                        match.shots_home = home_value
                        match.shots_away = away_value
                    elif stat_name == 'Shots on target':
                        match.shots_on_target_home = home_value
                        match.shots_on_target_away = away_value
                    elif stat_name == 'Corner kicks':
                        match.corners_home = home_value
                        match.corners_away = away_value
                    elif stat_name == 'Fouls':
                        match.fouls_home = home_value
                        match.fouls_away = away_value
                    elif stat_name == 'Yellow cards':
                        match.yellow_cards_home = home_value
                        match.yellow_cards_away = away_value
                    elif stat_name == 'Red cards':
                        match.red_cards_home = home_value
                        match.red_cards_away = away_value
            
            db.session.add(match)
            db.session.commit()
            
            logger.info(f"Match synchronized: {match.home_team_rel.name} vs {match.away_team_rel.name} (ID: {match.id})")
            return match
            
        except Exception as e:
            db.session.rollback()
            logger.error(f"Error syncing match {sofascore_match_data.get('id')}: {e}")
            raise
    
    def sync_player(self, sofascore_player_data, team_id):
        """
        Synchroniser un joueur depuis Sofascore
        
        Args:
            sofascore_player_data: Données du joueur depuis Sofascore
            team_id: ID de l'équipe du joueur
            
        Returns:
            Instance de Player
        """
        try:
            # Rechercher si le joueur existe déjà
            player = Player.query.filter_by(sofascore_id=sofascore_player_data['id']).first()
            
            if not player:
                player = Player(sofascore_id=sofascore_player_data['id'], team_id=team_id)
            
            # Mettre à jour les informations du joueur
            player.name = sofascore_player_data.get('name', player.name)
            player.full_name = sofascore_player_data.get('fullName', player.full_name)
            player.nationality = sofascore_player_data.get('country', {}).get('name', player.nationality)
            
            # Gérer la date de naissance
            birth_timestamp = sofascore_player_data.get('dateOfBirthTimestamp')
            if birth_timestamp:
                player.birth_date = datetime.fromtimestamp(birth_timestamp).date()
                
            player.age = sofascore_player_data.get('age', player.age)
            player.height = sofascore_player_data.get('height', player.height)
            player.weight = sofascore_player_data.get('weight', player.weight)
            player.position = sofascore_player_data.get('position', player.position)
            player.shirt_number = sofascore_player_data.get('shirtNumber', player.shirt_number)
            
            # Mettre à jour les statistiques
            stats = sofascore_player_data.get('statistics', {})
            if stats:
                player.matches_played = stats.get('matchesPlayed', player.matches_played)
                player.minutes_played = stats.get('minutesPlayed', player.minutes_played)
                player.goals = stats.get('goals', player.goals)
                player.assists = stats.get('assists', player.assists)
                player.yellow_cards = stats.get('yellowCards', player.yellow_cards)
                player.red_cards = stats.get('redCards', player.red_cards)
            
            player.market_value = sofascore_player_data.get('marketValue', {}).get('value', player.market_value)
            player.market_value_currency = sofascore_player_data.get('marketValue', {}).get('currency', player.market_value_currency)
            player.photo_url = sofascore_player_data.get('image', {}).get('url', player.photo_url)
            
            db.session.add(player)
            db.session.commit()
            
            logger.info(f"Player synchronized: {player.name} (ID: {player.id})")
            return player
            
        except Exception as e:
            db.session.rollback()
            logger.error(f"Error syncing player {sofascore_player_data.get('name')}: {e}")
            raise
    
    def sync_team_players(self, team_id):
        """
        Synchroniser tous les joueurs d'une équipe
        
        Args:
            team_id: ID de l'équipe dans notre base de données
            
        Returns:
            Liste des joueurs synchronisés
        """
        try:
            team = Team.query.get(team_id)
            if not team:
                raise ValueError(f"Team with ID {team_id} not found")
            
            # Récupérer les joueurs depuis Sofascore
            team_info = self.sofascore.get_team_info(team.sofascore_id)
            if not team_info:
                logger.warning(f"No team info found for team ID {team.sofascore_id}")
                return []
            
            players_data = team_info.get('players', [])
            synchronized_players = []
            
            for player_data in players_data:
                try:
                    player = self.sync_player(player_data, team_id)
                    synchronized_players.append(player)
                except Exception as e:
                    logger.error(f"Error syncing player: {e}")
                    continue
            
            logger.info(f"Team players synchronized for {team.name}: {len(synchronized_players)} players")
            return synchronized_players
            
        except Exception as e:
            logger.error(f"Error syncing team players for team ID {team_id}: {e}")
            raise
    
    def sync_today_matches(self):
        """
        Synchroniser les matches d'aujourd'hui
        
        Returns:
            Liste des matches synchronisés
        """
        try:
            matches_data = self.sofascore.get_matches_by_date()
            synchronized_matches = []
            
            for match_data in matches_data:
                try:
                    match = self.sync_match(match_data)
                    synchronized_matches.append(match)
                except Exception as e:
                    logger.error(f"Error syncing match: {e}")
                    continue
            
            logger.info(f"Today's matches synchronized: {len(synchronized_matches)} matches")
            return synchronized_matches
            
        except Exception as e:
            logger.error(f"Error syncing today's matches: {e}")
            raise
    
    def sync_live_matches(self):
        """
        Synchroniser les matches en direct
        
        Returns:
            Liste des matches en direct synchronisés
        """
        try:
            live_matches_data = self.sofascore.get_live_matches()
            synchronized_matches = []
            
            for match_data in live_matches_data:
                try:
                    match = self.sync_match(match_data)
                    synchronized_matches.append(match)
                except Exception as e:
                    logger.error(f"Error syncing live match: {e}")
                    continue
            
            logger.info(f"Live matches synchronized: {len(synchronized_matches)} matches")
            return synchronized_matches
            
        except Exception as e:
            logger.error(f"Error syncing live matches: {e}")
            raise
EOF
echo "✅ app/services/data_sync.py créé"

# 7. Utils
cat > app/utils/__init__.py << 'EOF'
# Utils package
EOF
echo "✅ app/utils/__init__.py créé"

cat > app/utils/database.py << 'EOF'
from app import db
from app.models.team import Team
from app.models.match import Match
from app.models.player import Player
import logging
from datetime import datetime, timedelta

logger = logging.getLogger(__name__)

def init_sample_data():
    """Initialiser des données d'exemple pour le développement"""
    try:
        # Vérifier si des données existent déjà
        if Team.query.count() > 0:
            logger.info("Database already contains data")
            return
        
        # Créer des équipes d'exemple
        teams = [
            Team(
                sofascore_id=1001,
                name="Paris Saint-Germain",
                short_name="PSG",
                country="France",
                founded=1970,
                stadium="Parc des Princes",
                stadium_capacity=47929
            ),
            Team(
                sofascore_id=1002,
                name="Olympique de Marseille",
                short_name="OM",
                country="France",
                founded=1899,
                stadium="Stade Vélodrome",
                stadium_capacity=67394
            ),
            Team(
                sofascore_id=1003,
                name="FC Bayern Munich",
                short_name="Bayern",
                country="Germany",
                founded=1900,
                stadium="Allianz Arena",
                stadium_capacity=75000
            ),
            Team(
                sofascore_id=1004,
                name="Borussia Dortmund",
                short_name="Dortmund",
                country="Germany",
                founded=1909,
                stadium="Signal Iduna Park",
                stadium_capacity=81365
            )
        ]
        
        for team in teams:
            db.session.add(team)
        
        db.session.commit()
        
        # Créer des matches d'exemple
        matches = [
            Match(
                sofascore_id=2001,
                home_team_id=teams[0].id,
                away_team_id=teams[1].id,
                home_score=3,
                away_score=1,
                competition="Ligue 1",
                round="Matchday 1",
                status="finished",
                match_date=datetime.utcnow() - timedelta(days=7),
                venue="Parc des Princes",
                attendance=45000,
                referee="Clément Turpin"
            ),
            Match(
                sofascore_id=2002,
                home_team_id=teams[2].id,
                away_team_id=teams[3].id,
                home_score=2,
                away_score=2,
                competition="Bundesliga",
                round="Matchday 1",
                status="finished",
                match_date=datetime.utcnow() - timedelta(days=5),
                venue="Allianz Arena",
                attendance=70000,
                referee="Felix Zwayer"
            ),
            Match(
                sofascore_id=2003,
                home_team_id=teams[0].id,
                away_team_id=teams[2].id,
                home_score=None,
                away_score=None,
                competition="Champions League",
                round="Group Stage",
                status="scheduled",
                match_date=datetime.utcnow() + timedelta(days=7),
                venue="Parc des Princes"
            )
        ]
        
        for match in matches:
            db.session.add(match)
        
        # Créer des joueurs d'exemple
        players = [
            Player(
                sofascore_id=3001,
                team_id=teams[0].id,
                name="Kylian Mbappé",
                full_name="Kylian Mbappé Lottin",
                nationality="France",
                birth_date=datetime(1998, 12, 20).date(),
                age=25,
                height=178,
                weight=73,
                position="FW",
                shirt_number=7,
                matches_played=25,
                minutes_played=2150,
                goals=20,
                assists=8,
                yellow_cards=3,
                red_cards=0,
                market_value=180.0,
                market_value_currency="€"
            ),
            Player(
                sofascore_id=3002,
                team_id=teams[0].id,
                name="Lionel Messi",
                full_name="Lionel Andrés Messi",
                nationality="Argentina",
                birth_date=datetime(1987, 6, 24).date(),
                age=36,
                height=170,
                weight=72,
                position="FW",
                shirt_number=30,
                matches_played=22,
                minutes_played=1850,
                goals=12,
                assists=15,
                yellow_cards=2,
                red_cards=0,
                market_value=45.0,
                market_value_currency="€"
            ),
            Player(
                sofascore_id=3003,
                team_id=teams[2].id,
                name="Harry Kane",
                full_name="Harry Edward Kane",
                nationality="England",
                birth_date=datetime(1993, 7, 28).date(),
                age=30,
                height=188,
                weight=86,
                position="FW",
                shirt_number=9,
                matches_played=20,
                minutes_played=1750,
                goals=22,
                assists=5,
                yellow_cards=1,
                red_cards=0,
                market_value=110.0,
                market_value_currency="€"
            )
        ]
        
        for player in players:
            db.session.add(player)
        
        db.session.commit()
        
        logger.info("Sample data initialized successfully")
        
    except Exception as e:
        db.session.rollback()
        logger.error(f"Error initializing sample data: {e}")
        raise
EOF
echo "✅ app/utils/database.py créé"

cat > app/utils/validators.py << 'EOF'
"""
Validators pour l'API Football
"""

from datetime import datetime

def validate_date(date_string):
    """
    Valider une chaîne de date au format ISO
    
    Args:
        date_string: Chaîne de date
        
    Returns:
        datetime.datetime si valide, None sinon
    """
    try:
        return datetime.fromisoformat(date_string.replace('Z', '+00:00'))
    except (ValueError, TypeError):
        return None

def validate_integer(value):
    """
    Valider une valeur entière
    
    Args:
        value: Valeur à valider
        
    Returns:
        int si valide, None sinon
    """
    try:
        return int(value)
    except (ValueError, TypeError):
        return None

def validate_float(value):
    """
    Valider une valeur flottante
    
    Args:
        value: Valeur à valider
        
    Returns:
        float si valide, None sinon
    """
    try:
        return float(value)
    except (ValueError, TypeError):
        return None

def validate_status(status):
    """
    Valider le statut d'un match
    
    Args:
        status: Statut à valider
        
    Returns:
        bool: True si valide
    """
    valid_statuses = ['scheduled', 'live', 'finished', 'postponed', 'cancelled']
    return status in valid_statuses

def validate_position(position):
    """
    Valider la position d'un joueur
    
    Args:
        position: Position à valider
        
    Returns:
        bool: True si valide
    """
    valid_positions = ['GK', 'DF', 'MF', 'FW', None]
    return position in valid_positions
EOF
echo "✅ app/utils/validators.py créé"

# 8. Tests
cat > tests/__init__.py << 'EOF'
# Package tests
EOF
echo "✅ tests/__init__.py créé"

cat > tests/conftest.py << 'EOF'
import pytest
from app import create_app, db
from app.config import TestingConfig

@pytest.fixture
def app():
    """Créer une application de test"""
    app = create_app(TestingConfig)
    
    with app.app_context():
        db.create_all()
        yield app
        db.session.remove()
        db.drop_all()

@pytest.fixture
def client(app):
    """Créer un client de test"""
    return app.test_client()

@pytest.fixture
def runner(app):
    """Créer un runner de commandes CLI"""
    return app.test_cli_runner()
EOF
echo "✅ tests/conftest.py créé"

cat > tests/test_models.py << 'EOF'
import pytest
from app.models.team import Team
from app.models.match import Match
from app.models.player import Player
from datetime import datetime

def test_team_creation():
    """Test de création d'une équipe"""
    team = Team(
        sofascore_id=123,
        name="Test Team",
        country="Test Country",
        founded=1900
    )
    
    assert team.name == "Test Team"
    assert team.country == "Test Country"
    assert team.founded == 1900
    assert team.sofascore_id == 123

def test_team_to_dict():
    """Test de la méthode to_dict() pour Team"""
    team = Team(
        sofascore_id=123,
        name="Test Team",
        country="Test Country"
    )
    
    team_dict = team.to_dict()
    
    assert team_dict['name'] == "Test Team"
    assert team_dict['country'] == "Test Country"
    assert team_dict['sofascore_id'] == 123
    assert 'created_at' in team_dict

def test_match_creation():
    """Test de création d'un match"""
    home_team = Team(name="Home Team", sofascore_id=1)
    away_team = Team(name="Away Team", sofascore_id=2)
    
    match = Match(
        sofascore_id=456,
        home_team_rel=home_team,
        away_team_rel=away_team,
        home_score=2,
        away_score=1,
        competition="Test League",
        status="finished",
        match_date=datetime.utcnow()
    )
    
    assert match.home_team_rel == home_team
    assert match.away_team_rel == away_team
    assert match.home_score == 2
    assert match.away_score == 1
    assert match.competition == "Test League"
    assert match.status == "finished"

def test_player_creation():
    """Test de création d'un joueur"""
    team = Team(name="Test Team", sofascore_id=1)
    
    player = Player(
        sofascore_id=789,
        team=team,
        name="Test Player",
        position="FW",
        shirt_number=10
    )
    
    assert player.name == "Test Player"
    assert player.position == "FW"
    assert player.shirt_number == 10
    assert player.team == team
    assert player.sofascore_id == 789
EOF
echo "✅ tests/test_models.py créé"

cat > tests/test_routes.py << 'EOF'
import pytest
import json
from datetime import datetime, timedelta

def test_api_index(client):
    """Test de l'endpoint racine de l'API"""
    response = client.get('/api/')
    assert response.status_code == 200
    
    data = json.loads(response.data)
    assert 'message' in data
    assert 'version' in data
    assert 'endpoints' in data

def test_health_check(client):
    """Test de l'endpoint health check"""
    response = client.get('/api/health')
    assert response.status_code == 200
    
    data = json.loads(response.data)
    assert data['status'] == 'healthy'

def test_get_teams_empty(client):
    """Test de récupération des équipes (base vide)"""
    response = client.get('/api/teams/')
    assert response.status_code == 200
    
    data = json.loads(response.data)
    assert 'teams' in data
    assert len(data['teams']) == 0
    assert data['total'] == 0

def test_get_matches_empty(client):
    """Test de récupération des matches (base vide)"""
    response = client.get('/api/matches/')
    assert response.status_code == 200
    
    data = json.loads(response.data)
    assert 'matches' in data
    assert len(data['matches']) == 0
    assert data['total'] == 0

def test_create_and_get_team(client, app):
    """Test de création et récupération d'une équipe"""
    with app.app_context():
        from app import db
        from app.models.team import Team
        
        # Créer une équipe
        team = Team(
            sofascore_id=999,
            name="Test Team API",
            country="Test Country"
        )
        db.session.add(team)
        db.session.commit()
        
        # Récupérer les équipes
        response = client.get('/api/teams/')
        assert response.status_code == 200
        
        data = json.loads(response.data)
        assert len(data['teams']) == 1
        assert data['teams'][0]['name'] == "Test Team API"
        assert data['total'] == 1

def test_get_today_matches(client, app):
    """Test de récupération des matches d'aujourd'hui"""
    with app.app_context():
        from app import db
        from app.models.team import Team
        from app.models.match import Match
        
        # Créer des équipes
        home_team = Team(sofascore_id=1, name="Home")
        away_team = Team(sofascore_id=2, name="Away")
        db.session.add(home_team)
        db.session.add(away_team)
        db.session.commit()
        
        # Créer un match pour aujourd'hui
        today_match = Match(
            sofascore_id=1001,
            home_team_id=home_team.id,
            away_team_id=away_team.id,
            match_date=datetime.utcnow(),
            status="scheduled"
        )
        db.session.add(today_match)
        
        # Créer un match pour hier
        yesterday_match = Match(
            sofascore_id=1002,
            home_team_id=home_team.id,
            away_team_id=away_team.id,
            match_date=datetime.utcnow() - timedelta(days=1),
            status="finished"
        )
        db.session.add(yesterday_match)
        
        db.session.commit()
        
        # Tester l'endpoint today
        response = client.get('/api/matches/today')
        assert response.status_code == 200
        
        data = json.loads(response.data)
        assert 'matches' in data
        # Uniquement le match d'aujourd'hui devrait être retourné
        assert len(data['matches']) == 1
        assert data['matches'][0]['sofascore_id'] == 1001

def test_pagination(client, app):
    """Test de la pagination"""
    with app.app_context():
        from app import db
        from app.models.team import Team
        
        # Créer 30 équipes
        for i in range(30):
            team = Team(
                sofascore_id=1000 + i,
                name=f"Team {i}",
                country="Test"
            )
            db.session.add(team)
        db.session.commit()
        
        # Page 1 avec 10 éléments
        response = client.get('/api/teams/?page=1&per_page=10')
        assert response.status_code == 200
        
        data = json.loads(response.data)
        assert len(data['teams']) == 10
        assert data['current_page'] == 1
        assert data['total'] == 30
        assert data['pages'] == 3
        
        # Page 2
        response = client.get('/api/teams/?page=2&per_page=10')
        assert response.status_code == 200
        
        data = json.loads(response.data)
        assert len(data['teams']) == 10
        assert data['current_page'] == 2

def test_invalid_date_filter(client):
    """Test de filtre de date invalide"""
    response = client.get('/api/matches/?date_from=invalid-date')
    assert response.status_code == 400
    
    data = json.loads(response.data)
    assert 'error' in data
EOF
echo "✅ tests/test_routes.py créé"

# 9. Fichiers racine
cat > run.py << 'EOF'
#!/usr/bin/env python3
"""
Point d'entrée de l'application Football API
"""

import os
from app import create_app
from app.config import DevelopmentConfig, ProductionConfig
from flask_migrate import MigrateCommand
from flask_script import Manager

# Déterminer l'environnement
env = os.environ.get('FLASK_ENV', 'development')

if env == 'production':
    config = ProductionConfig
else:
    config = DevelopmentConfig

app = create_app(config)

manager = Manager(app)
manager.add_command('db', MigrateCommand)

@manager.command
def init_db():
    """Initialiser la base de données avec des données d'exemple"""
    from app.utils.database import init_sample_data
    with app.app_context():
        init_sample_data()
    print("Base de données initialisée avec des données d'exemple")

@manager.command
def sync_today():
    """Synchroniser les matches d'aujourd'hui depuis Sofascore"""
    from app.services.data_sync import DataSyncService
    with app.app_context():
        service = DataSyncService()
        matches = service.sync_today_matches()
        print(f"{len(matches)} matches synchronisés")

@manager.command
def sync_live():
    """Synchroniser les matches en direct depuis Sofascore"""
    from app.services.data_sync import DataSyncService
    with app.app_context():
        service = DataSyncService()
        matches = service.sync_live_matches()
        print(f"{len(matches)} matches en direct synchronisés")

if __name__ == '__main__':
    manager.run()
EOF
echo "✅ run.py créé"

# 10. Docker
cat > docker/Dockerfile << 'EOF'
FROM python:3.9-slim

WORKDIR /app

# Installer les dépendances système
RUN apt-get update && apt-get install -y \
    gcc \
    g++ \
    postgresql-client \
    && rm -rf /var/lib/apt/lists/*

# Copier les requirements
COPY requirements.txt .

# Installer les dépendances Python
RUN pip install --no-cache-dir -r requirements.txt

# Copier l'application
COPY . .

# Créer un utilisateur non-root
RUN useradd -m -u 1000 football && chown -R football:football /app
USER football

# Variables d'environnement
ENV PYTHONPATH=/app
ENV FLASK_APP=run.py
ENV FLASK_ENV=production

# Port exposé
EXPOSE 5000

# Commande par défaut
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "4", "--threads", "2", "run:app"]
EOF
echo "✅ docker/Dockerfile créé"

cat > docker/init.sql << 'EOF'
-- Script d'initialisation de la base de données
CREATE DATABASE football_db;
CREATE DATABASE football_test_db;

-- Créer un utilisateur avec des privilèges
CREATE USER football_user WITH PASSWORD 'password';
ALTER USER football_user CREATEDB;

-- Accorder les privilèges
GRANT ALL PRIVILEGES ON DATABASE football_db TO football_user;
GRANT ALL PRIVILEGES ON DATABASE football_test_db TO football_user;
EOF
echo "✅ docker/init.sql créé"

# 11. Fichiers de configuration
cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  postgres:
    image: postgres:13-alpine
    container_name: football-postgres
    environment:
      POSTGRES_USER: football_user
      POSTGRES_PASSWORD: password
      POSTGRES_DB: football_db
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./docker/init.sql:/docker-entrypoint-initdb.d/init.sql
    networks:
      - football-network
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U football_user"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    container_name: football-redis
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data
    networks:
      - football-network
    command: redis-server --appendonly yes

  web:
    build:
      context: .
      dockerfile: docker/Dockerfile
    container_name: football-api
    ports:
      - "5000:5000"
    environment:
      FLASK_ENV: development
      DATABASE_URL: postgresql://football_user:password@postgres:5432/football_db
      REDIS_URL: redis://redis:6379/0
      SECRET_KEY: dev-secret-key-change-in-production
    volumes:
      - .:/app
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_started
    networks:
      - football-network
    command: >
      sh -c "python run.py db upgrade &&
             python run.py init_db &&
             gunicorn --bind 0.0.0.0:5000 --workers 4 --threads 2 run:app"

  nginx:
    image: nginx:alpine
    container_name: football-nginx
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf
      - ./ssl:/etc/nginx/ssl
    depends_on:
      - web
    networks:
      - football-network

volumes:
  postgres_data:
  redis_data:

networks:
  football-network:
    driver: bridge
EOF
echo "✅ docker-compose.yml créé"

cat > nginx.conf << 'EOF'
events {
    worker_connections 1024;
}

http {
    upstream football_api {
        server web:5000;
    }

    server {
        listen 80;
        server_name localhost;

        location / {
            proxy_pass http://football_api;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }

        location /api {
            proxy_pass http://football_api;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto $scheme;
        }
    }
}
EOF
echo "✅ nginx.conf créé"

cat > requirements.txt << 'EOF'
# Flask et extensions
Flask==2.3.2
Flask-SQLAlchemy==3.0.5
Flask-Migrate==4.0.4
Flask-CORS==4.0.0
Flask-Script==2.0.6

# Base de données
psycopg2-binary==2.9.6
SQLAlchemy==2.0.19

# Sofascore
sofascore-wrapper==0.0.4

# Environnement
python-dotenv==1.0.0

# Cache
redis==4.5.5

# Production
gunicorn==21.2.0

# Tests
pytest==7.4.0
pytest-flask==1.2.0
pytest-cov==4.1.0
requests-mock==1.11.0

# Développement
black==23.7.0
flake8==6.0.0
autopep8==2.0.2
EOF
echo "✅ requirements.txt créé"

cat > .env.example << 'EOF'
# Application
FLASK_ENV=development
SECRET_KEY=your-secret-key-here
DEBUG=True

# Database
DATABASE_URL=postgresql://football_user:password@localhost:5432/football_db
TEST_DATABASE_URL=postgresql://football_user:password@localhost:5432/football_test_db

# Redis
REDIS_URL=redis://localhost:6379/0

# Sofascore
SOFASCORE_CACHE_TIMEOUT=300

# Logging
LOG_LEVEL=INFO
EOF
echo "✅ .env.example créé"

cat > .gitignore << 'EOF'
# Python
__pycache__/
*.py[cod]
*$py.class
*.so
.Python
build/
develop-eggs/
dist/
downloads/
eggs/
.eggs/
lib/
lib64/
parts/
sdist/
var/
wheels/
*.egg-info/
.installed.cfg
*.egg
MANIFEST

# Virtual Environment
venv/
env/
ENV/
env.bak/
venv.bak/

# IDE
.vscode/
.idea/
*.swp
*.swo

# OS
.DS_Store
.DS_Store?
._*
.Spotlight-V100
.Trashes
ehthumbs.db
Thumbs.db

# Application
instance/
.env
.env.local
.env.development.local
.env.test.local
.env.production.local

# Database
*.sqlite
*.sqlite3

# Logs
*.log
logs/

# Coverage
.coverage
htmlcov/

# Migration
migrations/versions/*.py
!migrations/versions/.gitkeep

# Docker
*.db
docker-compose.override.yml
EOF
echo "✅ .gitignore créé"

cat > README.md << 'EOF'
# ⚽ Football API

API REST pour les données footballistiques utilisant le wrapper Sofascore.

## 🚀 Fonctionnalités

- **Matches** : Récupération, filtrage et statistiques des matches
- **Équipes** : Informations détaillées des équipes et joueurs
- **Joueurs** : Statistiques individuelles et classements
- **Synchronisation** : Synchronisation automatique avec Sofascore
- **Cache** : Mise en cache Redis pour les performances
- **Tests** : Tests unitaires et d'intégration complets

## 📋 Prérequis

- Python 3.9+
- PostgreSQL 13+
- Redis 7+
- Docker & Docker Compose (optionnel)

## 🔧 Installation

### 1. Installation avec Docker (recommandé)
```bash
docker-compose up -d
