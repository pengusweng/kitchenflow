import {
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Query,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiResponse,
  ApiTags,
} from '@nestjs/swagger';
import { UserRole } from '@prisma/client';
import { Authenticated } from '../auth/auth.guard';
import { Roles } from '../../shared/decorators/roles.decorator';
import { RolesGuard } from '../../shared/guards/roles.guard';
import { AuditService } from './audit.service';
import { NoAudit } from '../../shared/audit/audit.decorator';
import { AuditLogsResponseDTO } from './dto/audit-log-response.dto';
import { FindAuditLogsDTO } from './dto/find-audit-logs.dto';

@Controller('audit-logs')
@ApiTags('Audit logs')
@ApiBearerAuth()
@UseGuards(Authenticated, RolesGuard)
@Roles(UserRole.SUPERADMIN)
export class AuditController {
  constructor(private readonly service: AuditService) {}

  @Get()
  // Not audited: every page view and filter change wrote a row, burying real
  // activity under AUDIT_LOGS_VIEWED noise. Access is still owner-only.
  @NoAudit('viewing the trail would flood it with its own view rows')
  @ApiOperation({
    summary: 'List audit logs (owner).',
    description:
      'Newest first. Filters (exact action or a comma-separated list of actions, outcome, actor search, and an Asia/Manila from/to date range) combine using AND. Returns data plus pagination meta with per-outcome counts. Audit records are read-only through the API.',
  })
  @ApiResponse({
    status: 200,
    description: 'Paginated audit records.',
    type: AuditLogsResponseDTO,
  })
  @ApiResponse({ status: 400, description: 'Invalid query parameters.' })
  @ApiResponse({ status: 401, description: 'Missing or expired session.' })
  @ApiResponse({ status: 403, description: 'Owner access required.' })
  findAll(@Query() query: FindAuditLogsDTO) {
    return this.service.findAll(query);
  }

  @Get(':id')
  @NoAudit(
    'viewing an audit record would flood the trail with its own view rows',
  )
  @ApiOperation({ summary: 'Get one audit log entry (owner).' })
  @ApiResponse({ status: 200, description: 'The audit record.' })
  @ApiResponse({ status: 400, description: 'Invalid audit log ID.' })
  @ApiResponse({ status: 401, description: 'Missing or expired session.' })
  @ApiResponse({ status: 403, description: 'Owner access required.' })
  @ApiResponse({ status: 404, description: 'Audit log not found.' })
  findOne(@Param('id', ParseUUIDPipe) id: string) {
    return this.service.findOne(id);
  }
}
