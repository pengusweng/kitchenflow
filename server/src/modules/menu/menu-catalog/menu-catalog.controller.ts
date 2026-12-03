import {
  Audit,
  fromParam,
  fromResult,
} from '../../../shared/audit/audit.decorator';
import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  Req,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import {
  AssetsService,
  type AssetUpload,
  MAX_ASSET_BYTES,
} from '../../assets/assets.service';
import { MenuCatalogMultipartInterceptor } from './menu-catalog-multipart.interceptor';
import { UserRole } from '@prisma/client';
import { Roles } from '../../../shared/decorators/roles.decorator';
import { MenuItemSearchDTO } from '../menu-items/dto/find-all-menu-items.dto';
import { RolesGuard } from '../../../shared/guards/roles.guard';
import {
  Authenticated,
  type AuthenticatedRequest,
} from '../../auth/auth.guard';
import {
  CreateMenuCatalogDocs,
  FindAllMenuCatalogDocs,
  FindMenuCatalogDocs,
  MenuCatalogDocs,
  UpdateMenuCatalogDocs,
} from './docs/menu-catalog.docs';
import { FindMenuCatalogDTO } from './dto/catalog-menu-item.dto';
import { MenuCatalogSetupDTO } from './dto/menu-catalog-setup.dto';
import { UpdateMenuCatalogDTO } from './dto/update-menu-catalog.dto';
import { MenuCatalogService } from './menu-catalog.service';

const FILE_INTERCEPTOR = FileInterceptor('file', {
  limits: { fileSize: MAX_ASSET_BYTES, files: 1 },
});

@Controller('menu-catalog')
@MenuCatalogDocs()
@UseGuards(Authenticated, RolesGuard)
export class MenuCatalogController {
  constructor(
    private readonly menuCatalogService: MenuCatalogService,
    private readonly assetsService: AssetsService,
  ) {}

  @Post()
  @Audit({
    action: 'MENU_CATALOG_ENTRY_CREATED',
    snapshot: 'create',
    entity: 'menu_items',
    id: fromResult('menu_item_id'),
  })
  @CreateMenuCatalogDocs()
  @Roles(UserRole.SUPERADMIN)
  @UseInterceptors(FILE_INTERCEPTOR, MenuCatalogMultipartInterceptor)
  async create(
    @Body() dto: MenuCatalogSetupDTO,
    @UploadedFile() file: AssetUpload | undefined,
    @Req() request: AuthenticatedRequest,
  ) {
    // JSON requests carry an image URL or upload key (validated by the DTO);
    // multipart requests upload the file and use its stored key.
    if (file) {
      const asset = await this.assetsService.upload(
        request.session.user_id,
        file,
      );
      dto = { ...dto, menu_item: { ...dto.menu_item, img_url: asset.key } };
    }
    return this.menuCatalogService.create(dto, request.session.user_id);
  }

  @Get()
  @FindMenuCatalogDocs()
  async findCatalog(@Query() query: FindMenuCatalogDTO) {
    return this.menuCatalogService.findCatalog(query);
  }

  @Get('brand/:brandId')
  @FindAllMenuCatalogDocs()
  async findAll(
    @Param('brandId', ParseUUIDPipe) brandId: string,
    @Query() query: MenuItemSearchDTO,
  ) {
    return this.menuCatalogService.findAll(brandId, query);
  }

  @Patch(':id')
  @Audit({
    action: 'MENU_CATALOG_ENTRY_UPDATED',
    snapshot: 'update',
    entity: 'menu_items',
    id: fromParam('id'),
  })
  @UpdateMenuCatalogDocs()
  @Roles(UserRole.SUPERADMIN)
  @UseInterceptors(FILE_INTERCEPTOR, MenuCatalogMultipartInterceptor)
  async update(
    @Param('id', ParseUUIDPipe) menuItemId: string,
    @Body() dto: UpdateMenuCatalogDTO,
    @UploadedFile() file: AssetUpload | undefined,
    @Req() request: AuthenticatedRequest,
  ) {
    if (file) {
      const asset = await this.assetsService.upload(
        request.session.user_id,
        file,
      );
      dto = { ...dto, menu_item: { ...dto.menu_item, img_url: asset.key } };
    }
    return this.menuCatalogService.update(
      menuItemId,
      dto,
      request.session.user_id,
    );
  }
}
